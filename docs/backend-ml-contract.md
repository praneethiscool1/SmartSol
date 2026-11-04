# SmartSol mobile-to-backend contract

## Purpose

The Flutter app remains fully offline by default. A future consent screen may
send a summary-only payload to `POST /api/v1/analyze-session`; it must never
send raw frames, a database file, device identifiers, or user identity by
default.

## Request schema

Use `smartsol.session-summary.v1`. The payload requires:

- `consent_to_transmit: true`
- `data_source`: `simulated` or `physical_sensor`
- pressure-unit status
- session duration, eight named zone summaries, regional summaries, and quality flags
- optional deterministic gait metrics and baseline comparison

All eight zone values are normalized indices in the range 0–100 until physical
calibration is explicitly established. The canonical wire names are
`heel_medial`, `heel_lateral`, `midfoot_lateral`, `mth1`, `mth2_3`, `mth5`,
`big_toe`, and `toes_2_4`.

## Response schema

Responses use `smartsol.analysis-response.v1` and include provenance,
simulated/physical status, an assessment status, uncertainty, bounded
observations, limitations, and safe next steps. `model_status` is
`no_trained_model` until a documented, real-data experiment is completed.

## Privacy and safety

The backend rejects requests without consent. It makes no diagnosis, disease
probability, medication recommendation, or clinical claim. Gemini is not part
of this phase. Future provider calls must be backend-only, use environment
variables, validate structured output, and receive only consented summaries.
