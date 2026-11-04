from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

from .report import AnalysisResponse
from .session import SessionAnalysisRequest


class StrictModel(BaseModel):
    model_config = ConfigDict(extra="forbid")


class GeminiExplanationRequest(StrictModel):
    """Only a validated summary is accepted; raw frames and identifiers are absent."""

    session_summary: SessionAnalysisRequest
    consent_to_cloud_processing: bool


class GeminiStatusResponse(StrictModel):
    provider: Literal["google_gemini"] = "google_gemini"
    configured: bool
    model: str
    simulated_data_only: bool = True
    detail: str


class GeminiExplanationDraft(StrictModel):
    report_title: str = Field(min_length=1, max_length=120)
    session_summary: str = Field(min_length=1, max_length=1200)
    key_observations: list[str] = Field(min_length=1, max_length=6)
    baseline_explanation: str = Field(min_length=1, max_length=800)
    metric_explanations: list[str] = Field(min_length=1, max_length=6)
    data_quality_explanation: str = Field(min_length=1, max_length=800)
    safe_next_steps: list[str] = Field(min_length=1, max_length=5)
    professional_assessment_guidance: str = Field(min_length=1, max_length=800)
    limitations: list[str] = Field(min_length=1, max_length=6)
    is_demo: bool


class GeminiExplanationResponse(GeminiExplanationDraft):
    schema_version: Literal["smartsol.gemini-explanation.v1"] = (
        "smartsol.gemini-explanation.v1"
    )
    provider: Literal["google_gemini"] = "google_gemini"
    model: str
    generation_status: Literal["generated"] = "generated"
    source_analysis: AnalysisResponse
