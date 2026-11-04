from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


class StrictModel(BaseModel):
    model_config = ConfigDict(extra="forbid")


class Observation(StrictModel):
    kind: Literal["measured_observation", "statistical_deviation", "data_limitation"]
    message: str = Field(min_length=1, max_length=500)


class AnalysisResponse(StrictModel):
    schema_version: Literal["smartsol.analysis-response.v1"] = "smartsol.analysis-response.v1"
    provenance: Literal["backend_rule_engine_v1"] = "backend_rule_engine_v1"
    data_source: Literal["simulated", "physical_sensor"]
    assessment_status: Literal["demonstration_only", "insufficient_data", "pattern_observation"]
    model_status: Literal["no_trained_model"] = "no_trained_model"
    uncertainty: str
    observations: list[Observation]
    limitations: list[str]
    safe_next_steps: list[str]


class ModelStatusResponse(StrictModel):
    model_version: str = "not-trained"
    trained_model_available: bool = False
    clinical_validation_available: bool = False
    supported_tasks: list[str]
    limitation: str
