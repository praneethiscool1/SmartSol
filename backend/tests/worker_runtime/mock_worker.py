"""Test-only entry point that keeps the production native Fetch and quota path."""

from functools import partial

from fastapi import Request

from app.api.routes import get_explanation_provider
from app.services.gemini_worker import WorkerGeminiProvider, fetch_interaction
from app.services.worker_accounts import fetch_supabase_user, verify_email_account
from app.services.worker_protection import WorkerProtection
from app.services.worker_quota import reserve_quota
from worker import Default, GeminiQuota, app  # Re-export both runtime classes.


async def fetch_mock(url, headers, body, timeout):
    # Match production's route and use only the runner's synthetic upstream.
    assert url == "https://generativelanguage.googleapis.com/v1/interactions"
    return await fetch_interaction("http://127.0.0.1:18787/v1/interactions", headers, body, timeout)


async def mock_provider(request: Request):
    scope = request.scope
    env = scope["env"]
    return WorkerGeminiProvider(
        env, partial(reserve_quota, env, scope.get("smartsol_subject")), fetch_mock
    )


app.dependency_overrides[get_explanation_provider] = mock_provider


async def fetch_user_mock(url, key, token):
    assert url == "https://smartsol-smoke.supabase.co/auth/v1/user"
    return await fetch_supabase_user("http://127.0.0.1:18787/auth/v1/user", key, token)


async def check_account(env, token, subject):
    return await verify_email_account(env, token, subject, fetch_user_mock)


# Only test code may change the identity provider transport destination.
app.user_middleware = [entry for entry in app.user_middleware if entry.cls is not WorkerProtection]
app.add_middleware(WorkerProtection, account_check=check_account)
