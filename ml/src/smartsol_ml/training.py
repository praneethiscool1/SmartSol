import pandas as pd
from sklearn.model_selection import GroupShuffleSplit


class DataReadinessError(ValueError):
    pass


def participant_wise_split(
    features: pd.DataFrame,
    *,
    target_column: str,
    test_size: float = 0.2,
) -> tuple[pd.DataFrame, pd.DataFrame]:
    """Prepare a leakage-resistant split; it intentionally does not train a model."""
    if not (0.0 < test_size < 1.0):
        raise ValueError("test_size must be between 0.0 and 1.0 exclusive.")
    if target_column not in features.columns:
        raise DataReadinessError(f"Missing labelled target column: {target_column}")
    if features[target_column].isna().any():
        raise DataReadinessError(f"Target column '{target_column}' contains missing values.")
    if (features["source_type"] == "simulated").any():
        raise DataReadinessError("Simulated sessions must not be used for model training.")
    if not features["source_type"].eq("physical_sensor").all():
        raise DataReadinessError("Training requires explicitly physical_sensor provenance.")
    if features["participant_id"].isna().any() or features["participant_id"].astype(str).str.strip().eq("").any():
        raise DataReadinessError("Participant identifiers must be complete for leakage-safe splitting.")
    if features["participant_id"].nunique() < 2:
        raise DataReadinessError("Participant-wise evaluation needs at least two participants.")
    splitter = GroupShuffleSplit(n_splits=1, test_size=test_size, random_state=42)
    train_index, test_index = next(splitter.split(features, groups=features["participant_id"]))
    return features.iloc[train_index].copy(), features.iloc[test_index].copy()
