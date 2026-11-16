import pandas as pd

from .dataset import SENSOR_COLUMNS, validate_frame_dataset


def extract_session_features(frame: pd.DataFrame) -> pd.DataFrame:
    """Extract transparent, conventional features from validated eight-zone frames."""
    report = validate_frame_dataset(frame)
    if not report.valid:
        raise ValueError("Invalid dataset: " + "; ".join(report.errors))
    frame = frame.copy()
    frame[list(SENSOR_COLUMNS)] = frame[list(SENSOR_COLUMNS)].apply(pd.to_numeric)
    grouped = frame.groupby(["session_id", "participant_id", "source_type"], sort=False)
    records: list[dict[str, float | int | str]] = []
    for (session_id, participant_id, source_type), session in grouped:
        means = session.loc[:, SENSOR_COLUMNS].mean()
        maximums = session.loc[:, SENSOR_COLUMNS].max()
        rearfoot = float(means["heel_medial"] + means["heel_lateral"]) / 2
        forefoot = float(means[["mth1", "mth2_3", "mth5", "big_toe", "toes_2_4"]].mean())
        records.append({
            "session_id": session_id,
            "participant_id": participant_id,
            "source_type": source_type,
            "frame_count": len(session),
            "mean_load_index": float(means.mean()),
            "peak_load_index": float(maximums.max()),
            "rearfoot_load_index": rearfoot,
            "midfoot_load_index": float(means["midfoot_lateral"]),
            "forefoot_load_index": forefoot,
        })
    return pd.DataFrame.from_records(records)
