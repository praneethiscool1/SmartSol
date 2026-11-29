"""Worker-side access policy for authenticated SmartSol accounts."""

import asyncio
from datetime import datetime
import json
import re

MAX_USER_RESPONSE_BYTES = 32_768


class AccountVerificationUnavailable(RuntimeError):
    """The configured identity provider did not supply a usable decision."""


async def fetch_supabase_user(url, key, token):
    from js import AbortController, Object, fetch
    from pyodide.ffi import JsException, to_js

    controller = AbortController.new()
    reader = None
    options = to_js({
        "method": "GET",
        "headers": {
            "apikey": key,
            "Authorization": f"Bearer {token}",
            "Accept": "application/json",
            "Cache-Control": "no-store",
        },
        "redirect": "manual",  # Reject non-200 responses without forwarding the bearer token.
        "signal": controller.signal,
    }, dict_converter=Object.fromEntries)
    try:
        async with asyncio.timeout(4):
            response = await fetch(url, options)
            status = int(response.status)
            if status != 200 or response.body is None:
                return status, b""
            reader = response.body.getReader()
            data = bytearray()
            while True:
                chunk = await reader.read()
                if chunk.done:
                    return status, data
                if len(data) + chunk.value.byteLength > MAX_USER_RESPONSE_BYTES:
                    raise AccountVerificationUnavailable
                data.extend(chunk.value.to_bytes())
    finally:
        controller.abort()
        if reader is not None:
            try:
                reader.releaseLock()
            except JsException:
                pass


async def verify_email_account(env, token, subject, fetch_user=fetch_supabase_user):
    """Return the API status for denying access, or None for a verified account."""
    issuer = getattr(env, "AUTH_ISSUER", None)
    key = getattr(env, "SUPABASE_PUBLISHABLE_KEY", None)
    if not (isinstance(issuer, str)
            and re.fullmatch(r"https://[a-z0-9-]+\.supabase\.co/auth/v1", issuer)
            and isinstance(key, str)
            and re.fullmatch(r"sb_publishable_[A-Za-z0-9_-]{16,128}", key)):
        raise AccountVerificationUnavailable
    try:
        status, data = await fetch_user(issuer + "/user", key, token)
        if status in (401, 403, 404):
            return 401
        if status != 200 or len(data) > MAX_USER_RESPONSE_BYTES:
            raise AccountVerificationUnavailable
        user = json.loads(data)
        if not isinstance(user, dict) or user.get("id") != subject:
            raise AccountVerificationUnavailable
        email = user.get("email")
        confirmed = user.get("email_confirmed_at")
        if not isinstance(email, str) or not email.strip() or confirmed is None:
            return 403
        if not isinstance(confirmed, str) or len(confirmed) > 64:
            raise AccountVerificationUnavailable
        if datetime.fromisoformat(confirmed).utcoffset() is None:
            raise AccountVerificationUnavailable
    except Exception:
        raise AccountVerificationUnavailable from None
    return None
