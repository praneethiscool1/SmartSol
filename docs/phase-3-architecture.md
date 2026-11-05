# SmartSol AI — Phase 3 architecture

> [!NOTE]
> This document records the historical Phase 3 design decisions. For the current, canonical architectural specification of SmartSol, see [docs/architecture.md](architecture.md).

## Current offline foundation

The mobile application remains the source of truth for raw session frames and
local SQLite storage. Each frame contains eight normalized load indices, not
calibrated pressure units. The current simulator remains explicitly labelled
and cannot produce a clinical assessment.

`AnalyticsService` now creates a versioned `GaitAnalysis` summary containing
rearfoot-triggered loading-cycle candidates, estimated cadence, estimated
loading/stance/unloading timing, cycle variability, and quality checks. These
are single-insole, normalized-signal estimates. They are not a centre-of-
pressure measure, left-right symmetry measure, posture analysis, or diagnosis.

`PersonalBaselineService` builds a within-person reference only after five
valid sessions of the same measurement modality. Simulated sessions can form a
**demo-only** reference; they are never blended with future physical-sensor
sessions or presented as a health norm.

SQLite database version 2 stores the gait summary as `gait_json`. Existing
version-1 databases are migrated in place; their previous sessions load with an
explicit insufficient-data result rather than invented metrics.

## Responsibility boundary

| Component | Responsibility | Must not do |
| --- | --- | --- |
| Mobile analytics | Deterministic signal checks and measurable normalized-index summaries | Diagnose disease or invent physical pressure units |
| Baseline and ML | Compare valid sessions with the same user and modality | Treat an unusual session as a disease |
| FastAPI backend | Validate summary-only requests, consent, limits, and provider responses | Store an API key in the app |
| Gemini/provider | Explain validated analytics in plain language | Calculate raw metrics or issue a diagnosis |

## Next implementation stages

1. Create the Python ML workspace and reproducible, participant-wise dataset
   pipeline. No clinical classifier will be trained until suitable labelled
   sensor data and licences are documented.
2. Add a FastAPI service with typed request/response schemas, an offline
   fallback, `.env.example`, provider abstraction, timeouts, consent, and JSON
   validation. Raw frames and personally identifying information will not be
   sent by default.
3. Add the SmartSol AI report, trends, profile, and chat screens. The UI will
   distinguish measured observations, statistical deviations, future ML
   outputs, and medical diagnoses.
4. Replace the simulator at the existing `SensorDataSource` boundary only when
   BLE and calibrated physical hardware are ready. IMU features will remain
   unavailable until timestamped MPU-6050 data are supplied.

## Safety status

SmartSol is a student research prototype. It provides non-clinical, educational
pattern observations only. Persistent changes may be described as a reason to
consider a qualified clinician or physiotherapist, but the application must not
diagnose conditions, prescribe medicines, or provide individualized treatment.
