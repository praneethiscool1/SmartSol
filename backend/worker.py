"""Cloudflare entry point and internal quota coordinator."""

import re
from functools import partial

from fastapi import Request
from workers import DurableObject, Response, asgi

from app.api.routes import get_explanation_provider
from app.factory import create_app
from app.services.gemini_worker import WorkerGeminiProvider
from app.services.worker_protection import WorkerProtection
from app.services.worker_quota import SCHEMA, reserve_in_storage, reserve_quota

app = create_app()


async def worker_provider(request: Request):
    env = request.scope.get("env")
    reserve = partial(reserve_quota, env, request.scope.get("smartsol_subject"))
    return WorkerGeminiProvider(env, reserve)


class GeminiQuota(DurableObject):
    def __init__(self, ctx, env):
        self.sql = ctx.storage.sql
        self.env = env
        self.sql.exec(SCHEMA)

    async def fetch(self, request):
        if request.method != "POST" or request.url != "https://quota.internal/reserve":
            return Response("", status=404)
        subject = await request.text()
        if not re.fullmatch(r"[0-9a-f]{64}", subject):
            return Response("", status=400)
        try:
            global_limit = int(self.env.GEMINI_MAX_REQUESTS_PER_MINUTE)
            user_limit = int(self.env.GEMINI_MAX_USER_REQUESTS_PER_MINUTE)
            if not 1 <= user_limit <= global_limit <= 1000:
                raise ValueError
            allowed = reserve_in_storage(self.sql.exec, subject, global_limit, user_limit)
        except Exception:
            return Response("", status=503)
        return Response(None, status=204 if allowed else 429)


app.dependency_overrides[get_explanation_provider] = worker_provider
app.add_middleware(WorkerProtection)
Default = asgi.entrypoint(app)
