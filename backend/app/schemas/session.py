from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, model_validator


ZONE_NAMES = (
    "heel_medial",
    "heel_lateral",
    "midfoot_lateral",
    "mth1",
    "mth2_3",
    "mth5",
    "big_toe",
    "toes_2_4",
)


class StrictModel(BaseModel):
    model_config = ConfigDict(extra="forbid", allow_inf_nan=False)


class ZoneSummary(StrictModel):
    zone: Literal[
        "heel_medial",
        "heel_lateral",
        "midfoot_lateral",
        "mth1",
        "mth2_3",
        "mth5",
        "big_toe",
        "toes_2_4",
    ]
    average_load_index: float = Field(ge=0, le=100)
    minimum_load_index: float = Field(ge=0, le=100)
    maximum_load_index: float = Field(ge=0, le=100)

    @model_validator(mode="after")
    def check_bounds(self) -> "ZoneSummary":
        if (
            self.minimum_load_index > self.average_load_index + 1e-6
            or self.average_load_index > self.maximum_load_index + 1e-6
        ):
            raise ValueError("zone summary must satisfy minimum <= average <= maximum")
        return self


# A session is capped at 24 hours. Five cycles per second allows generous headroom
# above walking cadence even when the event detector overcounts.
MAX_DETECTED_CYCLES = 24 * 60 * 60 * 5
# More than 27 years at ten baseline sessions per day.
MAX_BASELINE_SESSIONS = 100_000


class GaitMetrics(StrictModel):
    detected_cycle_count: int = Field(ge=0, le=MAX_DETECTED_CYCLES)
    estimated_cadence_spm: float | None = Field(default=None, ge=0, le=300)
    estimated_stance_duration_ms: float | None = Field(default=None, ge=0)
    loading_duration_ms: float | None = Field(default=None, ge=0)
    unloading_duration_ms: float | None = Field(default=None, ge=0)
    step_interval_variability_percent: float | None = Field(default=None, ge=0)
    peak_load_variability_percent: float | None = Field(default=None, ge=0)


class BaselineComparison(StrictModel):
    baseline_session_count: int = Field(ge=5, le=MAX_BASELINE_SESSIONS)
    mean_load_percent_difference: float | None = None
    mean_load_z_score: float | None = None
    persistent_deviation_candidate: bool = False


class SessionAnalysisRequest(StrictModel):
    schema_version: Literal["smartsol.session-summary.v1"]
    consent_to_transmit: bool
    data_source: Literal["simulated", "physical_sensor"]
    pressure_unit_status: Literal["normalized_load_index", "calibrated_pressure"]
    session_duration_seconds: float = Field(gt=0, le=86400)
    zone_summaries: list[ZoneSummary] = Field(min_length=8, max_length=8)
    regional_load_indices: dict[str, float]
    data_quality_flags: list[str] = Field(default_factory=list, max_length=50)
    gait_metrics: GaitMetrics | None = None
    baseline_comparison: BaselineComparison | None = None
    user_context: str | None = Field(default=None, max_length=500)

    @model_validator(mode="after")
    def validate_zone_mapping(self) -> "SessionAnalysisRequest":
        if set(self.regional_load_indices) != {"Rearfoot", "Midfoot", "Forefoot"}:
            raise ValueError("Expected Rearfoot, Midfoot and Forefoot regional indices")
        supplied = {item.zone for item in self.zone_summaries}
        if supplied != set(ZONE_NAMES):
            raise ValueError("zone_summaries must contain each SmartSol zone exactly once")
        if any(value < 0 or value > 100 for value in self.regional_load_indices.values()):
            raise ValueError("regional load indices must be normalized values from 0 to 100")
        return self
