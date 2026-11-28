"""Explanation service boundary used by both deployments."""

from typing import Protocol, runtime_checkable

from ..schemas.gemini import GeminiExplanationResponse, GeminiStatusResponse
from ..schemas.report import AnalysisResponse
from ..schemas.session import SessionAnalysisRequest
from .gemini_errors import GeminiUnavailableError


class ExplanationProvider(Protocol):
    def status(self) -> GeminiStatusResponse: ...

    def explain(
        self, request: SessionAnalysisRequest, analysis: AnalysisResponse
    ) -> GeminiExplanationResponse: ...


class DisabledExplanationProvider:
    def status(self) -> GeminiStatusResponse:
        return GeminiStatusResponse(
            configured=False,
            model="gemini-3.6-flash",
            detail="Gemini is not configured on this backend. Local analysis remains available.",
        )

    def explain(
        self, request: SessionAnalysisRequest, analysis: AnalysisResponse
    ) -> GeminiExplanationResponse:
        raise GeminiUnavailableError("Gemini is not configured on this backend.")


@runtime_checkable
class AsyncExplanationProvider(Protocol):
    def status(self) -> GeminiStatusResponse: ...

    async def explain_async(
        self, request: SessionAnalysisRequest, analysis: AnalysisResponse
    ) -> GeminiExplanationResponse: ...
