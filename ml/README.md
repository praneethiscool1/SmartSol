# SmartSol ML workspace

This workspace validates eight-zone datasets and extracts transparent session
features. It includes a participant-wise split utility to prevent leakage when
labelled real datasets become available.

There is deliberately no trained model, clinical label set, or claimed accuracy
in this repository. Simulated data can exercise the pipeline but is blocked
from model training. Future models must use consented, appropriately licensed,
real sensor recordings with participant-wise evaluation.

Dataset frames use `session_id`, `participant_id`, `timestamp_ms`,
`source_type`, and the eight columns defined in `src/smartsol_ml/dataset.py`.

