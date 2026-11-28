from fastapi import FastAPI

from .api.routes import router
from .services.explanation_provider import (
    AsyncExplanationProvider,
    DisabledExplanationProvider,
    ExplanationProvider,
)


def create_app(provider: ExplanationProvider | AsyncExplanationProvider | None = None) -> FastAPI:
    app = FastAPI(
        title="SmartSol Analysis API",
        version="0.1.0",
        description="Consent-gated, non-clinical session-summary analysis for SmartSol.",
    )
    app.state.explanation_provider = (
        DisabledExplanationProvider() if provider is None else provider
    )
    app.include_router(router)

    @app.get("/health", tags=["system"])
    def health() -> dict[str, str]:
        return {"status": "ok", "service": "smartsol-backend", "mode": "offline"}

    return app
