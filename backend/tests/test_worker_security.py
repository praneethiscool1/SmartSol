import asyncio
import base64
import json
import sqlite3
import time
from concurrent.futures import ThreadPoolExecutor
from types import SimpleNamespace
from uuid import uuid4

import pytest
from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric import ec, utils
from fastapi.testclient import TestClient

from backend.app.factory import create_app
from backend.app.services.worker_accounts import (
    AccountVerificationUnavailable,
    MAX_USER_RESPONSE_BYTES,
    verify_email_account,
)
from backend.app.services.worker_auth import authenticate
from backend.app.services.worker_protection import WorkerProtection
from backend.app.services.worker_quota import SCHEMA, reserve_in_storage
from backend.tests.test_api import _payload

ISSUER = "https://synthetic.supabase.co/auth/v1"
SUBJECT = str(uuid4())
KEY = ec.generate_private_key(ec.SECP256R1())


def b64(data):
    return base64.urlsafe_b64encode(data).decode().rstrip("=")


numbers = KEY.public_key().public_numbers()
JWKS = json.dumps({"keys": [{
    "kid": "test", "alg": "ES256", "kty": "EC", "crv": "P-256",
    "x": b64(numbers.x.to_bytes(32, "big")), "y": b64(numbers.y.to_bytes(32, "big")),
}]})


def token(key=KEY, **overrides):
    now = int(time.time())
    claims = dict(iss=ISSUER, aud="authenticated", sub=SUBJECT, iat=now,
                  exp=now + 600, role="authenticated", is_anonymous=False)
    claims.update(overrides)
    header = b64(json.dumps({"alg": "ES256", "kid": "test"}).encode())
    message = f"{header}.{b64(json.dumps(claims).encode())}"
    r, s = utils.decode_dss_signature(key.sign(message.encode(), ec.ECDSA(hashes.SHA256())))
    return f"{message}.{b64(r.to_bytes(32, 'big') + s.to_bytes(32, 'big'))}"


async def verify(jwk, message, signature):
    assert jwk["x"] == json.loads(JWKS)["keys"][0]["x"]
    r, s = int.from_bytes(signature[:32], "big"), int.from_bytes(signature[32:], "big")
    try:
        KEY.public_key().verify(utils.encode_dss_signature(r, s), message, ec.ECDSA(hashes.SHA256()))
    except InvalidSignature:
        return False
    return True


@pytest.mark.parametrize("overrides", [
    {"exp": 1}, {"iss": "https://wrong.example"}, {"aud": "wrong"},
    {"sub": "untrusted"}, {"role": "service_role"}, {"is_anonymous": True},
    {"nbf": 9999999999},
])
def test_rejected_claims(overrides):
    assert asyncio.run(authenticate(token(**overrides), ISSUER, JWKS, verify)) is None


def test_signature_and_subject():
    assert asyncio.run(authenticate(token(), ISSUER, JWKS, verify)) == SUBJECT
    invalid = token(key=ec.generate_private_key(ec.SECP256R1()))
    assert asyncio.run(authenticate(invalid, ISSUER, JWKS, verify)) is None


def protected_client(rate_allowed=True, *, mode=None, allowed=SUBJECT, account_check=verify_email_account):
    async def check(binding, ip):
        return rate_allowed

    async def validate(value, issuer, jwks):
        return await authenticate(value, issuer, jwks, verify)

    protected = WorkerProtection(create_app(), verifier=validate, rate_check=check, account_check=account_check)

    async def with_bindings(scope, receive, send):
        scope["env"] = SimpleNamespace(
            AUTH_ISSUER=ISSUER, AUTH_PUBLIC_JWKS=JWKS, API_RATE_LIMIT=object(),
            AUTH_ACCESS_MODE=mode, AUTH_ALLOWED_SUBJECTS=allowed,
            SUPABASE_PUBLISHABLE_KEY="sb_publishable_synthetic_auth_key",
        )
        return await protected(scope, receive, send)

    return TestClient(with_bindings)


def test_protected_requests_and_spoofing():
    client = protected_client()
    analysis = "/api/v1/analyze-session"
    explanation = "/api/v1/ai/explain-session"
    assert client.get("/health").status_code == 200
    assert client.post(analysis, json=_payload()).status_code == 401
    assert client.post(explanation, json={}).status_code == 401
    headers = {"Authorization": f"Bearer {token()}"}
    assert client.post(analysis, headers=headers, json=_payload()).status_code == 200
    assert client.post(analysis, headers=headers, json={**_payload(), "user_id": str(uuid4())}).status_code == 422
    assert client.post(analysis, headers=headers, content=b"x" * 17000).status_code == 413
    body = {"session_summary": _payload(), "consent_to_cloud_processing": False}
    assert client.post(explanation, headers=headers, json=body).status_code == 403
    body.update(session_summary=_payload(source="physical_sensor"), consent_to_cloud_processing=True)
    assert client.post(explanation, headers=headers, json=body).status_code == 403
    assert protected_client(False).post(explanation, json={}).status_code == 429



def test_missing_allowlist_does_not_grant_access():
    headers = {"Authorization": f"Bearer {token()}"}
    assert protected_client(allowed="").post(
        "/api/v1/analyze-session", headers=headers, json=_payload()
    ).status_code == 403
    assert protected_client(mode="typo").post(
        "/api/v1/analyze-session", headers=headers, json=_payload()
    ).status_code == 503


@pytest.mark.parametrize(("reply_status", "user", "expected"), [
    (200, {"id": SUBJECT, "email": "fixture@example.invalid",
           "email_confirmed_at": "2026-11-29T00:00:00Z"}, 200),
    (200, {"id": SUBJECT, "email": "fixture@example.invalid",
           "email_confirmed_at": None, "user_metadata": {"email_verified": True}}, 403),
    (200, {"id": SUBJECT, "email": "", "email_confirmed_at": "2026-11-29T00:00:00Z"}, 403),
    (200, {"id": "different-user"}, 503),
    (401, {}, 401),
    (429, {}, 503),
    (502, {}, 503),
])
def test_verified_email_policy(reply_status, user, expected):
    bearer = token()
    lookups = []

    async def fetch(url, key, value):
        lookups.append(url)
        assert url == ISSUER + "/user"
        assert value == bearer
        assert key == "sb_publishable_synthetic_auth_key"
        return reply_status, json.dumps(user).encode()

    async def check(env, value, subject):
        return await verify_email_account(env, value, subject, fetch)

    client = protected_client(mode="verified_email", allowed="", account_check=check)
    path = "/api/v1/analyze-session"
    assert client.post(path, headers={"Authorization": "Bearer invalid"}, json=_payload()).status_code == 401
    assert lookups == []
    response = client.post(path, headers={"Authorization": f"Bearer {bearer}"}, json=_payload())
    assert response.status_code == expected
    assert len(lookups) == 1
    assert "fixture@example.invalid" not in response.text


@pytest.mark.parametrize("data", [b"x" * (MAX_USER_RESPONSE_BYTES + 1), b"invalid"])
def test_account_verification_rejects_unusable_responses(data):
    async def fetch(*_):
        return 200, data

    env = SimpleNamespace(AUTH_ISSUER=ISSUER, SUPABASE_PUBLISHABLE_KEY="sb_publishable_synthetic_auth_key")
    with pytest.raises(AccountVerificationUnavailable):
        asyncio.run(verify_email_account(env, token(), SUBJECT, fetch))


def test_sliding_global_and_user_quotas():
    with sqlite3.connect(":memory:") as db:
        db.execute(SCHEMA)
        def reserve(subject, now=100):
            return reserve_in_storage(lambda sql, *args: db.execute(sql, args), subject, 2, 1, now)
        assert reserve("alice")
        assert not reserve("alice")
        assert reserve("bob")
        assert not reserve("carol")
        assert reserve("carol", 160)


def test_concurrent_reservations_share_atomic_limits(tmp_path):
    path = tmp_path / "quota.sqlite"
    with sqlite3.connect(path) as db:
        db.execute(SCHEMA)

    def reserve(index):
        with sqlite3.connect(path, timeout=10) as db:
            return reserve_in_storage(lambda sql, *args: db.execute(sql, args),
                                      str(index % 2), 5, 3, 100)

    with ThreadPoolExecutor(max_workers=8) as executor:
        assert sum(executor.map(reserve, range(24))) == 5
