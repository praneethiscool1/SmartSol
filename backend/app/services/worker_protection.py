"""Worker-only request authorization and body limits."""

from starlette.responses import JSONResponse

from .gemini_worker import MAX_REQUEST_BYTES
from .worker_auth import MAX_TOKEN_BYTES, authenticate

PROTECTED = {"/api/v1/analyze-session", "/api/v1/ai/explain-session"}


async def check_rate(binding, key):
    from js import Object
    from pyodide.ffi import to_js

    return (await binding.limit(to_js({"key": key}, dict_converter=Object.fromEntries))).success


class WorkerProtection:
    def __init__(self, app, verifier=authenticate, rate_check=check_rate):
        self.app = app
        self.verifier = verifier
        self.rate_check = rate_check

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
                return await reject(413, "Session summary is too large.")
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
