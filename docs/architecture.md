# SmartSol Architecture & Technical Specification

This document provides a comprehensive, technically accurate architectural specification of the SmartSol system as currently implemented.

---

## 1. Architectural Principles & High-Level System Topology

SmartSol is designed around three core principles:
1. **Offline-First & Local Sovereignty:** The mobile application is completely functional without an internet connection. Sensor acquisition, SQLite storage, analytics, Centre-of-Load calculation, replay, and session comparison operate entirely on the device.
2. **Deterministic Background Acquisition:** Sensor sampling runs at 50 Hz on a dedicated background Dart isolate, ensuring zero frame drops from UI rendering or layout calculations.
3. **Strict Privacy & Consent Boundaries:** Zero raw sensor frames or personally identifiable information (PII) ever leave the mobile device. The optional backend accepts only high-level summary metrics under explicit user consent.

```mermaid
flowchart TD
    subgraph SENSING ["1. Sensing & Concurrency Layer"]
        Isolate["Dedicated Background Isolate\n(SimulatedSensorDataSource)\n• 50 Hz Periodic Timer (20 ms)\n• Waveform Synthesis Engine"]
        Port["Dart SendPort / ReceivePort\n(Cross-Isolate IPC)"]
        Isolate -->|SensorFrame Stream| Port
    end

    subgraph CONTROLLER ["2. State Management & Persistence Layer"]
        SC["SessionController\n• Frame Buffering\n• UI Throttling (33 ms)\n• Diagnostic Pipeline Counters"]
        Port -->|High-Frequency Stream| SC

        SQLite[("SQLite Database (Schema v3)\n• sessions table (metrics + diagnostics JSON)\n• frames table (indexed by session & sequence)")]
        SC -->|On Session Stop & Save| SQLite
    end

    subgraph ANALYTICS ["3. Biomechanical Analytics Engines"]
        COL["CentreOfLoadService\n• Instantaneous 2D Centroid\n• Cycle & Average Trajectories\n• Swing Threshold (< 5.0)"]
        Gait["Gait Analysis Engine\n• Stance & Swing Detection\n• Loading & Unloading Durations\n• Cadence & Step Estimation"]
        Baseline["PersonalBaselineService\n• 5-Session Requirement\n• Per-Zone Mean & StdDev\n• Longitudinal Deviations"]
        SQLite --> COL & Gait & Baseline
    end

    subgraph PRESENTATION ["4. Mobile Presentation & Interaction Layer"]
        LiveUI["Live Session View\n• Plantar Load Silhouette\n• Live Cadence & Timer"]
        SummaryUI["Session Summary View\n• 8-Zone Distribution Bars/Silhouette\n• CoL Trajectory Visualizer\n• Gait Phase Breakdown"]
        ReplayUI["Historical Replay View\n• Scrubbable Timeline (0.5x, 1x, 2x)\n• Synchronized CoL Point"]
        CompareUI["Comparison & Trends View\n• Dual-Session Delta Analysis\n• Longitudinal Historical Trend Chart"]
        SC --> LiveUI
        COL & Gait & Baseline --> SummaryUI & ReplayUI & CompareUI
    end

    subgraph BACKEND ["5. Optional Backend & Cloud AI Layer"]
        Gateway["BackendGateway (HTTP Client)"]
        FastAPI["FastAPI Local Server (Port 8000)\n• /api/v1/analyze-session\n• /api/v1/models/status"]
        Gemini["Google Gemini Cloud API\n(gemini-3.6-flash via google-genai)\n• /api/v1/ai/explain-session"]
        
        SummaryUI -.->|Consent 1: Local Backend| Gateway
        Gateway -->|HTTP POST Summary| FastAPI
        FastAPI -.->|Consent 2: Cloud Processing| Gemini
    end
```

---

## 2. Sensor Data Source & 50 Hz Background-Isolate Acquisition

### A. SensorDataSource Interface
The abstract contract [`SensorDataSource`](file:///d:/Storage/Codex/SmartSol/mobile/lib/services/sensor_data_source.dart) defines the lifecycle:
- `Stream<SensorFrame> get frames`: Continuous broadcast stream of timestamped sensor frames.
- `SensorStreamStatus get status`: Stream lifecycle state (`idle`, `streaming`, `paused`).
- `Future<void> start()`: Begins sampling.
- `Future<void> pause()` / `Future<void> resume()`: Controls active recording without tearing down the stream.
- `Future<void> stop()`: Halts sampling.

### B. Background-Isolate Concurrency Architecture
In [`SimulatedSensorDataSource`](file:///d:/Storage/Codex/SmartSol/mobile/lib/services/simulated_sensor_data_source.dart), frame generation runs entirely in a separate Dart isolate spawned via `Isolate.spawn(_simulatorIsolateEntryPoint, ...)`:
- **Timer Decoupling:** Uses `Timer.periodic(const Duration(milliseconds: 20))` (50 Hz). Because it executes in an independent OS thread/isolate, UI layout passes, shader compilations, and CustomPainter repaints cannot block or stutter acquisition.
- **Microsecond Synchronization:** Each frame carries a monotonic integer `sequence` and a `timestamp` anchored to the session start time plus the isolate's high-precision `Stopwatch.elapsed`.
- **Inter-Isolate Messaging:** Frames are dispatched over a primitive `SendPort`. A bidirectional command protocol handles `pause`, `resume`, and `stop` gracefully.
- **Physical Device Empirical Verification:** Verified on a Motorola Moto G57 Power (Android 14) during Session 19 and Session 20:
  - 1,763 frames generated over 35.297 seconds.
  - Mean interval: 20.000 ms.
  - Observed acquisition frequency: 49.95 Hz.
  - Zero dropped frames, zero intervals $\ge 40\text{ ms}$.

---

## 3. SessionController & Pipeline Buffering

[`SessionController`](file:///d:/Storage/Codex/SmartSol/mobile/lib/controllers/session_controller.dart) manages active recording independently of screen widgets:
- **State Machine:** Governed by `SessionPhase` (`idle`, `recording`, `paused`, `saving`).
- **Memory Buffering:** During active recording, incoming `SensorFrame` objects accumulate in a contiguous `List<SensorFrame> _frames`.
- **UI Throttling:** While the background isolate pushes samples at 50 Hz (20 ms interval), notifying Flutter UI listeners at 50 Hz causes unnecessary widget rebuilds. `SessionController` throttles UI notifications via `_uiNotificationInterval = const Duration(milliseconds: 33)` (~30 fps refresh), ensuring the UI remains fluid while 100% of the 50 Hz frames are captured.
- **Diagnostic Pipeline Counters:** Tracks three discrete counters throughout every session:
  - `framesReceived`: Frames delivered over the isolate port to `SessionController._onFrame` (Stage D).
  - `framesAccepted`: Frames validated and appended to the session buffer during active recording (Stage E).
  - `framesPersisted`: Frames committed to SQLite (Stage F).
- **Asynchronous Teardown & Lifecycle Boundary Accounting:** When the user taps stop, `SessionController` halts active duration timing and transitions `_phase` to `saving`. Concurrently, `_sensorSource.stop()` sends an asynchronous IPC command to stop the background isolate. If a trailing tick is emitted by the isolate during the IPC handshake, `framesReceived` accurately counts its delivery at Stage D, while Stage E safely rejects it from the recording buffer because recording has ended. This 1-frame delta reflects clean lifecycle boundary enforcement rather than data loss; `hasDroppedFrames` evaluates to `false` because all session frames were preserved without gaps.
- **Timing Statistics:** Resolves `SamplingIntervalStats` directly from frame timestamps (observed frequency, first-to-last span frequency, minimum, median, and maximum interval).

---

## 4. Biomechanical Analytics Engine

### A. Canonical Anatomical Zones
SmartSol maps eight discrete anatomical plantar regions in fixed canonical order:

| Index | Zone Identifier | Anatomical Region | Coordinate ($x, y$) |
| :---: | :--- | :--- | :---: |
| 0 | `heelMedial` | Rearfoot (Medial Calcaneus) | $(0.57, 0.82)$ |
| 1 | `heelLateral` | Rearfoot (Lateral Calcaneus) | $(0.43, 0.82)$ |
| 2 | `midfootLateral` | Midfoot (Lateral Arch / Cuboid) | $(0.36, 0.58)$ |
| 3 | `mth1` | Forefoot (1st Metatarsal Head) | $(0.57, 0.40)$ |
| 4 | `mth2_3` | Forefoot (2nd/3rd Metatarsal Heads) | $(0.47, 0.32)$ |
| 5 | `mth5` | Forefoot (5th Metatarsal Head) | $(0.31, 0.39)$ |
| 6 | `bigToe` | Hallux | $(0.64, 0.13)$ |
| 7 | `toes2_4` | Lesser Toes | $(0.39, 0.15)$ |

> **Note on coordinate orientation:** The plantar foot map is rendered as seen from underneath a left foot (medial/inner side with the big toe on the right $x > 0.5$, lateral/outer side on the left $x < 0.5$, heel at the bottom $y \to 1.0$).

### B. AnalyticsService & InsightService
- **[`AnalyticsService`](file:///d:/Storage/Codex/SmartSol/mobile/lib/services/analytics_service.dart):** Computes per-zone mean, minimum, and maximum load indices; regional load distributions (Rearfoot: zones 0–1; Midfoot: zone 2; Forefoot: zones 3–7); estimated step counts (both feet, estimated from single-foot strides); and estimated cadence in steps per minute (both feet, ~100–120 spm in healthy adults).
- **[`InsightService`](file:///d:/Storage/Codex/SmartSol/mobile/lib/services/insight_service.dart):** Generates deterministic rule-based evaluation cards covering loading asymmetry, cadence regularity, and sensor quality flags.

---

## 5. Centre-of-Load (CoL) Engine

Implemented in [`CentreOfLoadService`](file:///d:/Storage/Codex/SmartSol/mobile/lib/services/centre_of_load_service.dart):

### A. Mathematical Formulation
For any frame $k$ with zone loads $L_i \ge 0$ and canonical zone coordinates $(x_i, y_i)$:

$$X_{\text{CoL}} = \frac{\sum_{i=0}^{7} L_i \cdot x_i}{\sum_{i=0}^{7} L_i}, \quad Y_{\text{CoL}} = \frac{\sum_{i=0}^{7} L_i \cdot y_i}{\sum_{i=0}^{7} L_i}$$

- **Swing-Phase Guard:** When $\sum_{i=0}^{7} L_i < 5.0$, the function returns `null`. This prevents mathematical singularities (division by zero) and avoids plotting erratic centroids during non-weight-bearing swing phases.
- **Spatial Alignment:** Calculated $(X, Y)$ values match the normalized $[0.0, 1.0] \times [0.0, 1.0]$ coordinate space of [`FootPressureMap`](file:///d:/Storage/Codex/SmartSol/mobile/lib/widgets/foot_pressure_map.dart) ($y=0.0$ at toe, $y=1.0$ at heel).

### B. Trajectory Models
1. **Instantaneous Point (`CentreOfLoadPoint`):** Preserves sequence number, timestamp, and total load for exact temporal synchronization.
2. **Session Trajectory (`CentreOfLoadTrajectory`):** Full session stance-phase trajectory with counts of stance vs swing frames.
3. **Cycle-Averaged Trajectory (`CycleTrajectory`):** Aggregates multiple detected gait cycles into a single normalized stance-phase trajectory showing the characteristic heel-to-toe progression.

---

## 6. Gait Analysis Model

[`GaitAnalysisService`](file:///d:/Storage/Codex/SmartSol/mobile/lib/services/gait_analysis_service.dart) processes time-series load data:
- **Cycle Segmentation:** Detects stance cycles by thresholding the aggregate foot load curve against baseline noise.
- **Phase Durations:** Estimates:
  - *Loading duration:* From initial heel contact to peak stance load.
  - *Unloading duration:* From peak stance load to toe-off.
  - *Stance duration:* Total contact time ($\text{loading} + \text{unloading}$).
- **Single-Peak Limitation:** Current cycle detection uses a single-peak profile. A flat mid-stance plateau is not independently segmented by this model.

---

## 7. Personal Baseline Service

[`PersonalBaselineService`](file:///d:/Storage/Codex/SmartSol/mobile/lib/services/personal_baseline_service.dart) tracks long-term biomechanical characteristics:
- **Inclusion Criteria:** Requires at least **5 valid sessions** ($\ge 30$ seconds active duration, $\ge 100$ samples, zero fatal quality flags).
- **Metric Formulation:** Computes per-zone mean load ($\mu_z$) and sample standard deviation ($\sigma_z$).
- **Longitudinal Evaluation:** Computes $Z$-scores for any new session:

$$Z_z = \frac{L_{z, \text{session}} - \mu_z}{\sigma_z}$$

- Sessions deviating significantly ($|Z| > 2.0$) are flagged as noticeable loading pattern changes.

---

## 8. Local SQLite Storage & Schema Version 3

Implemented in [`SqliteSessionStorage`](file:///d:/Storage/Codex/SmartSol/mobile/lib/services/sqlite_session_storage.dart):

### A. Database Schema
```sql
-- Schema Version 3
CREATE TABLE sessions (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    started_at_ms INTEGER NOT NULL,
    ended_at_ms INTEGER NOT NULL,
    active_duration_ms INTEGER NOT NULL,
    is_simulated INTEGER NOT NULL,
    sample_count INTEGER NOT NULL,
    estimated_steps INTEGER NOT NULL,
    cadence_spm REAL,
    average_json TEXT NOT NULL,
    minimum_json TEXT NOT NULL,
    maximum_json TEXT NOT NULL,
    regional_json TEXT NOT NULL,
    quality_json TEXT NOT NULL,
    gait_json TEXT NOT NULL,                -- Added in Schema v2
    diagnostics_json TEXT NOT NULL DEFAULT '{}' -- Added in Schema v3
);

CREATE TABLE frames (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    session_id INTEGER NOT NULL,
    offset_ms INTEGER NOT NULL,
    sequence INTEGER NOT NULL,
    loads_json TEXT NOT NULL,
    FOREIGN KEY(session_id) REFERENCES sessions(id) ON DELETE CASCADE
);

CREATE INDEX frames_session_sequence ON frames(session_id, sequence);
```

### B. Migration Path
- **v1 $\to$ v2:** Added `gait_json` column to store full gait cycle breakdowns.
- **v2 $\to$ v3:** Added `diagnostics_json` column to persist pipeline diagnostics and timing stats.

---

## 9. Interactive Session Replay Engine

[`SessionReplayController`](file:///d:/Storage/Codex/SmartSol/mobile/lib/services/session_replay_controller.dart):
- **Timestamp Fidelity:** Uses original microsecond frame timestamps to reproduce authentic recorded time progression.
- **$O(1)$ Centroid Lookup:** Precomputes instantaneous CoL points for all frames upon controller instantiation, eliminating runtime centroid recalculation overhead at 50 Hz replay.
- **Playback Controls:** Pause, resume, frame-step forward/backward, reset, and speed multiplier scaling ($0.5\times, 1.0\times, 2.0\times$).
- **Scrubbing:** Interactive timeline slider allows random access to any frame within the recording.

---

## 10. Session Comparison & Longitudinal Trends

### A. Dual-Session Comparison
[`SessionComparisonScreen`](file:///d:/Storage/Codex/SmartSol/mobile/lib/screens/session_comparison_screen.dart):
- **Chronological Sorting:** Automatically sorts sessions into *Older (Session A)* and *Newer (Session B)*.
- **Differential Mathematics:** Calculates absolute ($\Delta = L_{\text{new}} - L_{\text{old}}$) and percentage ($\% = \frac{\Delta}{L_{\text{old}}} \times 100$) shifts. Zero denominators safely return null rather than producing `Infinity` or `NaN`.
- **Regional Load Shifts:** Visualizes rearfoot, midfoot, and forefoot redistribution.
- **Modality Guard:** Displays an explicit warning banner if comparing simulated data against physical hardware data.

### B. Longitudinal Trend Visualization
[`LongitudinalTrendChart`](file:///d:/Storage/Codex/SmartSol/mobile/lib/widgets/longitudinal_trend_chart.dart):
- Plots chronological metrics across historical recordings.
- Selectable metrics: Mean Load Index, Cadence (SPM), Stance Duration (ms), and Step Variability (%).
- Time window filters: 7 days, 30 days, 90 days, or All Time.

---

## 11. Canonical Export Pipeline

[`SessionExportService`](file:///d:/Storage/Codex/SmartSol/mobile/lib/services/session_export_service.dart):
- **Platform Channel:** Uses `com.smartsol.smartsol_mobile/share` to interact with Android native file saving (Scoped Storage) and system share sheets.
- **CSV Specification:**
  - Header lines contain legal disclaimers, metadata, session metrics, observed frequencies, and interval statistics.
  - Body contains canonical columns: `timestamp_iso,offset_ms,sequence,heel_medial,heel_lateral,midfoot_lateral,mth1,mth2_3,mth5,big_toe,toes_2_4`.
- **JSON Specification:** Complete structured document containing metadata, aggregate metrics, gait cycle details, pipeline diagnostics, and interval statistics.
- **Database Immutability:** Export actions read existing records and never mutate database state.

---

## 12. FastAPI Backend & Gemini AI Integration

### A. Endpoints & Data Contracts
The backend ([`backend/app/main.py`](file:///d:/Storage/Codex/SmartSol/backend/app/main.py)) exposes five endpoints:
- `GET /health`: Liveness probe (`{"status": "ok", "service": "smartsol-backend", "mode": "offline"}`).
- `GET /api/v1/models/status`: Machine learning status (reports rule engine baseline; confirms no clinical model is trained).
- `POST /api/v1/analyze-session`: Accepts session summary metrics and returns deterministic rule-based insights.
- `GET /api/v1/ai/status`: Reports Gemini configuration status and model name without leaking keys.
- `POST /api/v1/ai/explain-session`: Generates structured educational text from summary data via Gemini.

### B. Gemini Integration Architecture
- **Official SDK:** Built with Google GenAI SDK (`google-genai` v2.3+).
- **Default Model:** Configured to `gemini-3.6-flash`.
- **Two-Tier Consent Gate:**
  1. `consent_to_transmit`: Confirms user permission to transmit summary to the local backend.
  2. `consent_to_cloud_processing`: Separate explicit consent required before cloud transmission to Gemini.
- **Simulation Enforcement:** Rejects any session where `data_source != "simulated"`. Physical hardware data is never sent to Gemini in this phase.
- **Interactions Configuration:** Configured with `store=false` (no training retention), 60-second timeout, and rate-limiting (5 requests/minute).

---

## 13. System Boundaries & Medical Disclaimers

1. **Non-Clinical Software:** SmartSol is not medical software or a diagnostic system.
2. **Normalized Load vs Calibrated Pressure:** Sensor values indicate relative load index (0–100), not calibrated physical pressure in kilopascals (kPa).
3. **Centre-of-Load vs Centre-of-Pressure:** The calculated CoL trajectory is a spatial centroid of eight zones, not a continuous high-resolution force plate CoP.
4. **Educational AI Output:** Gemini-generated summaries provide plain-language explanations of recorded patterns and must never be interpreted as clinical diagnoses or medical advice.
