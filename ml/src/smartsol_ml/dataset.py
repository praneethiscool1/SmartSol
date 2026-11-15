from dataclasses import dataclass

import numpy as np
import pandas as pd

SENSOR_COLUMNS = (
    "heel_medial", "heel_lateral", "midfoot_lateral", "mth1",
    "mth2_3", "mth5", "big_toe", "toes_2_4",
)
REQUIRED_COLUMNS = ("session_id", "participant_id", "timestamp_ms", "source_type", *SENSOR_COLUMNS)


@dataclass(frozen=True)
class DatasetValidationReport:
    valid: bool
    errors: tuple[str, ...]
    warnings: tuple[str, ...]
    session_count: int
    participant_count: int
    contains_simulated_data: bool


def validate_frame_dataset(frame: pd.DataFrame) -> DatasetValidationReport:
    errors: list[str] = []
    warnings: list[str] = []
    missing = sorted(set(REQUIRED_COLUMNS).difference(frame.columns))
    if missing:
        return DatasetValidationReport(False, (f"Missing columns: {', '.join(missing)}",), (), 0, 0, False)
    if frame.empty:
        errors.append("Dataset has no frame rows.")
    try:
        values = frame.loc[:, SENSOR_COLUMNS].to_numpy(dtype=float)
        if not np.isfinite(values).all():
            errors.append("Sensor values must be finite.")
        if ((values < 0) | (values > 100)).any():
            errors.append("Normalized sensor values must be within 0 to 100.")
    except (ValueError, TypeError):
        errors.append("Sensor column values must be numeric.")
    ordered = frame.sort_values(["session_id", "timestamp_ms"])
    timestamp_deltas = ordered.groupby("session_id")["timestamp_ms"].diff().dropna()
    if (timestamp_deltas <= 0).any():
        errors.append("Timestamps must increase within each session.")
    contains_simulated = (frame["source_type"] == "simulated").any()
    if contains_simulated:
        warnings.append("Simulated rows are allowed for pipeline tests but cannot train clinical models.")
    if (frame["source_type"] == "simulated").all() and not frame.empty:
        warnings.append("Dataset contains no physical-sensor recordings.")
    return DatasetValidationReport(
        not errors,
        tuple(errors),
        tuple(warnings),
        int(frame["session_id"].nunique()),
        int(frame["participant_id"].nunique()),
        bool(contains_simulated),
    )
