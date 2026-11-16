"""Reproducible local validation and feature extraction. No training or upload."""
import argparse
import json
from dataclasses import asdict
from pathlib import Path
from .import_export import load_mobile_export
from .dataset import validate_frame_dataset
from .features import extract_session_features


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("export", type=Path)
    parser.add_argument("--participant-id", required=True, help="Pseudonymous local identifier")
    parser.add_argument("--output", type=Path, required=True, help="New output directory; existing files are never overwritten")
    args = parser.parse_args()
    try:
        frames = load_mobile_export(args.export, participant_id=args.participant_id)
        features = extract_session_features(frames)
        report = validate_frame_dataset(frames)
        args.output.mkdir(parents=True, exist_ok=False)
        frames.to_csv(args.output / "validated_frames.csv", index=False)
        features.to_csv(args.output / "session_features.csv", index=False)
        (args.output / "validation.json").write_text(json.dumps(asdict(report), indent=2), encoding="utf-8")
    except (ValueError, KeyError, TypeError, OSError) as error:
        parser.exit(2, f"Validation failed: {error}\n")
    print(f"Validated {len(frames)} frames; {len(features)} session(s). Simulated: {report.contains_simulated_data}. No model trained.")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
