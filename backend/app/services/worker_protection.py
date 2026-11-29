"""Worker-only request authorization and body limits."""

import re

from starlette.responses import JSONResponse

from .gemini_worker import MAX_REQUEST_BYTES
from .worker_accounts import AccountVerificationUnavailable, verify_email_account
from .worker_auth import MAX_TOKEN_BYTES, authenticate

PROTECTED = {"/api/v1/analyze-session", "/api/v1/ai/explain-session"}


_SIZE_ERROR = "Session summary is too large."


class InvalidRequestBody(Exception):
    def __init__(self, status, detail):
        super().__init__(detail)
        self.status = status


async def read_bounded_body(request):
    # Content-Length can reject early, but the stream is authoritative for size.
    lengths = request.headers.get_all("content-length", [])
    if lengths:
        if len(lengths) != 1 or not re.fullmatch(r"[0-9]+", lengths[0]):
            raise InvalidRequestBody(400, "Invalid Content-Length.")
        # Compare the decimal length without converting attacker-controlled digits.
        length = lengths[0].lstrip("0") or "0"
        limit = str(MAX_REQUEST_BYTES)
        if (len(length), length) > (len(limit), limit):
            raise InvalidRequestBody(413, _SIZE_ERROR)

    if not request.body:
        return None

    reader = request.body.getReader()
    data = bytearray()
    try:
        while True:
            chunk = await reader.read()
            if chunk.done:
                return bytes(data)
            if len(data) + chunk.value.byteLength > MAX_REQUEST_BYTES:
                # Do not copy the oversized chunk or continue reading the stream.
                try:
                    await reader.cancel()
                except Exception:
                    pass  # A peer may have disconnected before cancellation.
                raise InvalidRequestBody(413, _SIZE_ERROR)
            data.extend(chunk.value.to_bytes())
    finally:
        reader.releaseLock()


async def check_rate(binding, key):
    from js import Object
    from pyodide.ffi import to_js

    return (await binding.limit(to_js({"key": key}, dict_converter=Object.fromEntries))).success


class WorkerProtection:
    def __init__(self, app, verifier=authenticate, rate_check=check_rate,
                 account_check=verify_email_account):
        self.app = app
        self.verifier = verifier
        self.rate_check = rate_check
        self.account_check = account_check

    async def __call__(self, scope, receive, send):
        if (scope["type"] != "http" or scope.get("method") != "POST"
                or scope.get("path", "").rstrip("/") not in PROTECTED):
            return await self.app(scope, receive, send)

        async def reject(status, detail, headers=None):
            return await JSONResponse(
                {"detail": detail}, status_code=status, headers=headers
            )(scope, receive, send)

        env = scope.get("env")
        headers = scope.get("headers", [])
        ip = next((value for name, value in headers if name == b"cf-connecting-ip"), b"unknown")
        try:
            if not await self.rate_check(env.API_RATE_LIMIT, ip[:64].decode("ascii")):
                return await reject(429, "Too many requests.")
        except Exception:
            return await reject(503, "Request protection is unavailable.")

        auth = [value for name, value in headers if name == b"authorization"]
        if len(auth) == 1 and len(auth[0]) <= MAX_TOKEN_BYTES + 7:
            scheme, _, token = auth[0].decode("ascii", errors="replace").partition(" ")
            if scheme.lower() == "bearer":
                subject = await self.verifier(
                    token, getattr(env, "AUTH_ISSUER", None), getattr(env, "AUTH_PUBLIC_JWKS", None)
                )
                if subject:
                    mode = getattr(env, "AUTH_ACCESS_MODE", None) or "approved_testers"
                    if mode == "approved_testers":
                        allowed = getattr(env, "AUTH_ALLOWED_SUBJECTS", None)
                        testers = {entry.strip() for entry in (allowed or "").split(",") if entry.strip()}
                        if subject not in testers:
                            return await reject(403, "This account does not have SmartSol staging access.")
                    elif mode == "verified_email":
                        try:
                            denial = await self.account_check(env, token, subject)
                        except AccountVerificationUnavailable:
                            return await reject(503, "Could not verify your SmartSol account. Try again later.")
                        if denial == 401:
                            return await reject(401, "Sign in again to use hosted SmartSol reports.",
                                                {"WWW-Authenticate": "Bearer"})
                        if denial == 403:
                            return await reject(403, "Confirm your email before requesting a hosted SmartSol report.")
                        if denial is not None:
                            return await reject(503, "Request protection is unavailable.")
                    else:
                        return await reject(503, "Request protection is unavailable.")
                    scope["smartsol_subject"] = subject
                    return await self._bounded_request(scope, receive, send, reject)
        return await reject(401, "Valid sign-in required.", {"WWW-Authenticate": "Bearer"})

    async def _bounded_request(self, scope, receive, send, reject):
        data = bytearray()
        while True:
            event = await receive()
            if event["type"] == "http.disconnect":
                return
            chunk = event.get("body", b"")
            if len(data) + len(chunk) > MAX_REQUEST_BYTES:
                return await reject(413, _SIZE_ERROR)
            data.extend(chunk)
            if not event.get("more_body"):
                break
        pending = True

        async def bounded_receive():
            nonlocal pending
            if pending:
                pending = False
                return {"type": "http.request", "body": bytes(data)}
            return await receive()

        return await self.app(scope, bounded_receive, send)
