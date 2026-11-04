from fastapi import FastAPI

from .api.routes import router

app = FastAPI(
    title="SmartSol Analysis API",
    version="0.1.0",
    description="Consent-gated, non-clinical session-summary analysis for SmartSol.",
)
app.include_router(router)


@app.get("/health", tags=["system"])
def health() -> dict[str, str]:
    return {"status": "ok", "service": "smartsol-backend", "mode": "offline"}
