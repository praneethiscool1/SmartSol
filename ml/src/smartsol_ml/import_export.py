"""Local-only import of an explicitly exported SmartSol recording."""
import hashlib
import json
from pathlib import Path
import pandas as pd
from .dataset import SENSOR_COLUMNS, validate_frame_dataset


def load_mobile_export(path: str | Path, *, participant_id: str) -> pd.DataFrame:
    if not participant_id.strip():
        raise ValueError("Supply a pseudonymous participant ID, not a name.")
    raw = Path(path).read_bytes()
    payload = json.loads(raw)
    if payload.get("export_metadata", {}).get("export_version") != "1.0":
        raise ValueError("Unsupported SmartSol export version.")
    session = payload["session"]
    if type(session.get("is_simulated")) is not bool:
        raise ValueError("Explicit simulated/physical provenance is required.")
    frames = session.get("frames")
    if not isinstance(frames, list) or not frames:
        raise ValueError("Export must include non-empty recorded frames.")
    times = pd.to_datetime([frame["timestamp"] for frame in frames], utc=True, errors="raise")
    session_id = f"export-{hashlib.sha256(raw).hexdigest()[:16]}"
    rows = []
    for frame, timestamp in zip(frames, times):
        values = frame.get("loads")
        if not isinstance(values, list) or len(values) != 8:
            raise ValueError("Each frame needs the canonical eight-zone array.")
        row = dict(zip(SENSOR_COLUMNS, values))
        row.update(session_id=session_id, participant_id=participant_id,
                   timestamp_ms=(timestamp - times[0]).total_seconds() * 1000,
                   source_type="simulated" if session["is_simulated"] else "physical_sensor")
        rows.append(row)
    result = pd.DataFrame(rows)
    report = validate_frame_dataset(result)
    if not report.valid:
        raise ValueError("Invalid exported recording: " + "; ".join(report.errors))
    return result
