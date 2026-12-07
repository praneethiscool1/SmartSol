from fastapi import FastAPI, Request
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse

from .schemas.gemini import GeminiExplanationRequest
from .schemas.session import (
    BaselineComparison, GaitMetrics, SessionAnalysisRequest, ZoneSummary,
)

from .api.routes import router
from .services.explanation_provider import (
    AsyncExplanationProvider,
    DisabledExplanationProvider,
    ExplanationProvider,
)


# Dictionary keys and unexpected field names in an error location can come from
# the client. Include only known schema locations and array indexes.
_VALIDATION_LOCATIONS = {
    "body", "query", "path", "header", "cookie", "Rearfoot", "Midfoot", "Forefoot",
} | {
    name
    for model in (GeminiExplanationRequest, SessionAnalysisRequest, ZoneSummary,
                  GaitMetrics, BaselineComparison)
    for name in model.model_fields
}
_VALIDATION_MESSAGES = {
    "extra_forbidden": "Unexpected field.",
    "missing": "Field is required.",
    "json_invalid": "Invalid JSON.",
    "greater_than": "Value is below the allowed range.",
    "greater_than_equal": "Value is below the allowed range.",
    "less_than_equal": "Value is above the allowed range.",
    "too_long": "Too many items.",
    "too_short": "Too few items.",
}


async def validation_error(_request: Request, exc: RequestValidationError) -> JSONResponse:
    detail = [
        {
            "loc": [
                part if isinstance(part, int) or part in _VALIDATION_LOCATIONS else "<field>"
                for part in error["loc"]
            ],
            "msg": _VALIDATION_MESSAGES.get(error["type"], "Invalid value."),
            "type": error["type"],
        }
        for error in exc.errors()
    ]
    return JSONResponse(status_code=422, content={"detail": detail})


def create_app(
    provider: ExplanationProvider | AsyncExplanationProvider | None = None,
    *,
    expose_docs: bool = True,
) -> FastAPI:
    app = FastAPI(
        title="SmartSol Analysis API",
        version="0.1.0",
        description="Consent-gated, non-clinical session-summary analysis for SmartSol.",
        openapi_url="/openapi.json" if expose_docs else None,
    )
    app.state.explanation_provider = (
        DisabledExplanationProvider() if provider is None else provider
    )
    app.add_exception_handler(RequestValidationError, validation_error)
    app.include_router(router)

    @app.get("/health", tags=["system"])
    async def health() -> dict[str, str]:
        return {"status": "ok", "service": "smartsol-backend", "mode": "offline"}

    return app
