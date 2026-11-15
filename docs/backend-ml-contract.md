# SmartSol Mobile-to-Backend Contract

## 1. Architectural Purpose

The Flutter app remains fully offline by default. When the user requests an AI report, summary-only payloads may be sent to the local FastAPI backend. The mobile app never transmits raw sensor frames, time-series data, local database files, device identifiers, or user identities.

## 2. Request Endpoints

### A. Local Rule Engine Analysis: `POST /api/v1/analyze-session`
Accepts `smartsol.session-summary.v1`. The payload requires:
- `consent_to_transmit: true`
- `data_source`: `"simulated"` or `"physical_sensor"`
- `unit`: `"normalized"` (internal indices 0–100, mapped to 0–400 kPa for user display) or `"calibrated"` (future calibrated physical pressure)
- Session duration (`active_duration_seconds`)
- Eight canonical named zone summaries: `heel_medial`, `heel_lateral`, `midfoot_lateral`, `mth1`, `mth2_3`, `mth5`, `big_toe`, and `toes_2_4`
- Regional load indices: `Rearfoot`, `Midfoot`, `Forefoot`
- Data quality flags (`quality_flags`)
- Optional deterministic gait metrics (`gait_analysis`) and baseline comparison (`baseline_comparison`)

### B. Gemini Cloud Explanations: `POST /api/v1/ai/explain-session`
Accepts `smartsol.gemini-explanation-request.v1`. In addition to the session summary, it requires:
- `consent_to_cloud_processing: true`
- Verification that `data_source == "simulated"` (physical sensor data is strictly rejected)

For detailed Gemini configuration and privacy guarantees, see [`docs/gemini-setup.md`](gemini-setup.md).

## 3. Response Schemas

### A. Rule Engine Response (`smartsol.analysis-response.v1`)
Includes:
- `provenance`: identifies the analyzing engine
- `data_source`: `"simulated"` or `"physical_sensor"`
- `assessment_status`: categorical evaluation status
- `uncertainty`: confidence score and uncertainty description
- `observations`: bounded rule-based findings
- `limitations`: explicit disclosure that no trained clinical model exists
- `safe_next_steps`: user-facing educational guidance

### B. Gemini Explanation Response (`smartsol.gemini-explanation.v1`)
Provides structured, non-clinical explanations in plain language:
- `headline`: high-level summary observation
- `key_observations`: structured bullet points explaining the recorded pattern
- `biomechanical_context`: educational explanation of stance and load progression
- `things_to_monitor`: non-prescriptive things to watch for in subsequent recordings
- `disclaimer`: mandatory simulation and non-medical advisory notices

## 4. Privacy and Safety Guarantees

1. The backend rejects any request missing explicit consent (`HTTP 403 Forbidden`).
2. SmartSol makes no diagnosis, disease probability calculation, or medication recommendation.
3. All Gemini calls originate from the backend; the mobile app never stores or manages cloud API keys.
