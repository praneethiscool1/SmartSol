import pandas as pd
import pytest

from smartsol_ml.dataset import SENSOR_COLUMNS, validate_frame_dataset
from smartsol_ml.features import extract_session_features
from smartsol_ml.training import DataReadinessError, participant_wise_split


def _simulated_frames() -> pd.DataFrame:
    rows = []
    for session_id in ("demo-1", "demo-2"):
        for index in range(4):
            row = {
                "session_id": session_id,
                "participant_id": "demo-participant",
                "timestamp_ms": index * 100,
                "source_type": "simulated",
            }
            row.update({column: 10.0 + index for column in SENSOR_COLUMNS})
            rows.append(row)
    return pd.DataFrame(rows)


def test_simulated_fixture_is_valid_but_explicitly_not_real_training_data() -> None:
    report = validate_frame_dataset(_simulated_frames())
    assert report.valid
    assert report.contains_simulated_data
    assert any("cannot train" in warning for warning in report.warnings)


def test_feature_extraction_produces_one_row_per_session() -> None:
    features = extract_session_features(_simulated_frames())
    assert len(features) == 2
    assert set(("mean_load_index", "forefoot_load_index")).issubset(features.columns)


def test_training_split_rejects_simulated_sessions() -> None:
    features = extract_session_features(_simulated_frames())
    features["label"] = "placeholder"
    with pytest.raises(DataReadinessError, match="Simulated"):
        participant_wise_split(features, target_column="label")


def test_validate_frame_dataset_handles_non_numeric_gracefully() -> None:
    frames = _simulated_frames()
    frames["heel_medial"] = frames["heel_medial"].astype(object)
    frames.loc[0, "heel_medial"] = "invalid_string"
    report = validate_frame_dataset(frames)
    assert not report.valid
    assert any("numeric" in err.lower() for err in report.errors)


def test_participant_wise_split_validates_test_size() -> None:
    features = pd.DataFrame({
        "session_id": ["s1", "s2"],
        "participant_id": ["p1", "p2"],
        "source_type": ["physical_sensor", "physical_sensor"],
        "label": [1.0, 2.0],
    })
    with pytest.raises(ValueError, match="test_size"):
        participant_wise_split(features, target_column="label", test_size=0.0)
    with pytest.raises(ValueError, match="test_size"):
        participant_wise_split(features, target_column="label", test_size=1.0)


def test_participant_wise_split_rejects_nan_targets() -> None:
    features = pd.DataFrame({
        "session_id": ["s1", "s2"],
        "participant_id": ["p1", "p2"],
        "source_type": ["physical_sensor", "physical_sensor"],
        "label": [1.0, None],
    })
    with pytest.raises(DataReadinessError, match="missing values"):
        participant_wise_split(features, target_column="label")



@pytest.mark.parametrize("column,value", [("source_type", "unknown"), ("participant_id", None), ("timestamp_ms", float("inf")), ("timestamp_ms", "broken")])
def test_invalid_metadata_returns_validation_errors(column, value):
    frames = _simulated_frames()
    frames[column] = frames[column].astype(object)
    frames.loc[0, column] = value
    assert not validate_frame_dataset(frames).valid


def test_out_of_order_timestamps_are_not_silently_sorted():
    frames = _simulated_frames()
    frames.loc[1, "timestamp_ms"] = 300
    frames.loc[3, "timestamp_ms"] = 100
    assert not validate_frame_dataset(frames).valid


def test_mixed_provenance_within_session_is_rejected():
    frames = _simulated_frames()
    frames.loc[1, "source_type"] = "physical_sensor"
    assert not validate_frame_dataset(frames).valid


def test_mobile_import_preserves_simulated_provenance(tmp_path):
    import json
    from smartsol_ml.import_export import load_mobile_export
    payload = {"export_metadata": {"export_version": "1.0"}, "session": {
        "is_simulated": True, "frames": [
            {"timestamp": "2026-11-15T10:00:00.000", "loads": [10] * 8},
            {"timestamp": "2026-11-15T10:00:00.020", "loads": [20] * 8}]}}
    path = tmp_path / "demo.json"
    path.write_text(json.dumps(payload))
    frame = load_mobile_export(path, participant_id="demo-participant")
    assert frame.source_type.eq("simulated").all()
    assert frame.timestamp_ms.tolist() == [0, 20]
    features = extract_session_features(frame)
    assert features.mean_load_index.iloc[0] == 15
    payload["session"]["is_simulated"] = "false"
    path.write_text(json.dumps(payload))
    with pytest.raises(ValueError, match="provenance"):
        load_mobile_export(path, participant_id="demo-participant")
