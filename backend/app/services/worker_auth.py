"""Verify signed Supabase user access tokens at the Worker boundary."""

import base64
import json
import re
import time
from functools import lru_cache
from uuid import UUID

MAX_TOKEN_BYTES = 8192
_TOKEN_PART = re.compile(r"[A-Za-z0-9_-]+", re.ASCII)


def _decode(part):
    if not _TOKEN_PART.fullmatch(part):
        raise ValueError("Invalid token encoding")
    return base64.urlsafe_b64decode(part + "=" * (-len(part) % 4))


@lru_cache(maxsize=4)
def _public_keys(raw):
    keys = json.loads(raw)["keys"]
    if not isinstance(keys, list) or not 1 <= len(keys) <= 8:
        raise ValueError("Invalid public key configuration")
    result = {}
    for key in keys:
        if (key.get("kty"), key.get("crv")) != ("EC", "P-256"):
            continue
        if key.get("alg", "ES256") != "ES256" or key.get("use", "sig") != "sig":
            continue
        kid = key["kid"]
        if kid in result or "d" in key:
            raise ValueError("Invalid public key configuration")
        result[kid] = {name: key[name] for name in ("kty", "crv", "x", "y")}
    if not result:
        raise ValueError("No ES256 public keys")
    return result


async def verify_es256(jwk, message, signature):
    from js import Object, Uint8Array, crypto
    from pyodide.ffi import to_js

    algorithm = to_js({"name": "ECDSA", "namedCurve": "P-256"}, dict_converter=Object.fromEntries)
    public_key = await crypto.subtle.importKey(
        "jwk", to_js(jwk, dict_converter=Object.fromEntries), algorithm, False, to_js(["verify"])
    )
    params = to_js({"name": "ECDSA", "hash": "SHA-256"}, dict_converter=Object.fromEntries)
    return await crypto.subtle.verify(
        params, public_key, Uint8Array.new(to_js(signature)), Uint8Array.new(to_js(message))
    )


async def authenticate(token, issuer, jwks, verify=verify_es256):
    if not issuer or not jwks or len(jwks) > 16384:
        return None
    try:
        if len(token) > MAX_TOKEN_BYTES:
            return None
        header_part, claims_part, signature_part = token.split(".")
        header = json.loads(_decode(header_part))
        claims = json.loads(_decode(claims_part))
        signature = _decode(signature_part)
        if header.get("alg") != "ES256" or "crit" in header or len(signature) != 64:
            return None
        key = _public_keys(jwks).get(header.get("kid"))
        if key is None:
            return None
        now = time.time()
        exp, issued = claims["exp"], claims["iat"]
        if type(exp) is not int or type(issued) is not int:
            return None
        if not (issued <= now + 30 and now < exp and 0 < exp - issued <= 3600):
            return None
        if "nbf" in claims and (type(claims["nbf"]) is not int or claims["nbf"] > now):
            return None
        audience = claims["aud"]
        if audience not in ("authenticated", ["authenticated"]):
            return None
        if (claims["iss"] != issuer or claims["role"] != "authenticated"
                or claims["is_anonymous"] is not False):
            return None
        subject = str(UUID(claims["sub"]))
        if await verify(key, f"{header_part}.{claims_part}".encode("ascii"), signature):
            return subject
    except Exception:
        # Invalid input and verifier failures both fail closed without exposing data.
        return None
    return None
