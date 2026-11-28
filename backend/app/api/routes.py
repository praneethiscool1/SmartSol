from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Request, status
from starlette.concurrency import run_in_threadpool

from ..schemas.gemini import (
    GeminiExplanationRequest,
    GeminiExplanationResponse,
    GeminiStatusResponse,
)
from ..schemas.report import ModelStatusResponse
from ..schemas.session import SessionAnalysisRequest
from ..services.analysis_service import SessionAnalysisService
from ..services.explanation_provider import AsyncExplanationProvider, ExplanationProvider
from ..services.gemini_errors import (
    GeminiProviderError,
    GeminiRateLimitError,
    GeminiTimeoutError,
    GeminiUnavailableError,
)

router = APIRouter(prefix="/api/v1", tags=["SmartSol analysis"])
analysis_service = SessionAnalysisService()


async def get_explanation_provider(request: Request) -> ExplanationProvider | AsyncExplanationProvider:
    return request.app.state.explanation_provider


Provider = Annotated[ExplanationProvider | AsyncExplanationProvider, Depends(get_explanation_provider)]


@router.post("/analyze-session")
async def analyze_session(payload: SessionAnalysisRequest):
    if not payload.consent_to_transmit:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Explicit consent is required before transmitting session summaries.",
        )
    return analysis_service.analyze(payload)


@router.get("/models/status", response_model=ModelStatusResponse)
async def model_status() -> ModelStatusResponse:
    return ModelStatusResponse(
        supported_tasks=[
            "dataset validation",
            "eight-zone feature extraction",
            "local personal-baseline experiments",
        ],
        limitation=(
            "No model is trained or clinically validated. Training requires suitable real, labelled datasets."
        ),
    )


@router.get("/ai/status", response_model=GeminiStatusResponse)
async def gemini_status(provider: Provider) -> GeminiStatusResponse:
    return provider.status()


@router.post("/ai/explain-session", response_model=GeminiExplanationResponse)
async def explain_session_with_gemini(
    payload: GeminiExplanationRequest,
    provider: Provider,
) -> GeminiExplanationResponse:
    session = payload.session_summary
    if not session.consent_to_transmit:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Local backend consent is required before processing a session summary.",
        )
    if not payload.consent_to_cloud_processing:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Separate consent is required before sending a summary to Gemini.",
        )
    if session.data_source != "simulated":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Gemini is limited to simulated demonstration data in this phase.",
        )
    try:
        analysis = analysis_service.analyze(session)
        if isinstance(provider, AsyncExplanationProvider):
            return await provider.explain_async(session, analysis)
        return await run_in_threadpool(provider.explain, session, analysis)
    except GeminiTimeoutError as error:
        raise HTTPException(
            status_code=status.HTTP_504_GATEWAY_TIMEOUT,
            detail="Gemini request timed out upstream. Local SmartSol analysis remains available.",
        ) from error
    except GeminiUnavailableError as error:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=str(error)) from error
    except GeminiRateLimitError as error:
        raise HTTPException(status_code=status.HTTP_429_TOO_MANY_REQUESTS, detail=str(error)) from error
    except GeminiProviderError as error:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="Gemini could not provide an explanation. Local SmartSol analysis remains available.",
        ) from error
