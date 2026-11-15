# SmartSol — Plantar Load & Gait Analytics Platform

SmartSol is an offline-first research prototype and software platform for recording, analyzing, visualizing, and comparing eight-zone plantar load distributions and gait dynamics from an instrumented insole.

> [!IMPORTANT]
> **Research Prototype Notice & Medical Disclaimer**  
> SmartSol is **not** a certified medical device and does not provide clinical diagnoses, medical advice, or treatment recommendations. Current sensor values represent **normalized load indices (0–100)** derived from a simulated sensor model or raw ADC codes, **not** calibrated physical pressure in kPa. Centre-of-Load trajectories and gait phase models are computational approximations for exploratory and research purposes.

---

## System Overview & Core Capabilities

SmartSol provides an end-to-end architecture bridging physical/simulated sensing, high-frequency background data acquisition, local offline persistence, deterministic biomechanical analytics, longitudinal tracking, interactive session replay, cross-session comparison, export, and optional AI explanations.

```mermaid
flowchart LR
    subgraph DataAcquisition ["Acquisition Layer"]
        Isolate["Dedicated Background Isolate\n(50 Hz Timer / Waveform Engine)"]
        HW["Future: ESP32 BLE GATT\n(8-Channel Insole Mux)"]
    end

    subgraph MobileApp ["Flutter Mobile Application (Offline-First)"]
        SC["SessionController\n(Pipeline Buffering & UI Throttling)"]
        DB[("SQLite Database\n(Schema v3: Sessions, Frames, Diagnostics)")]
        Analytics["Biomechanical Analytics\n(AnalyticsService, CentreOfLoadService)"]
        UI["Interactive UI / UX\n(Live Map, Summary, Replay, Comparison, Trends)"]
        Export["Export Service\n(Canonical CSV & JSON + Diagnostics)"]
    end

    subgraph BackendCloud ["Optional Backend & Cloud AI"]
        API["FastAPI Local Server\n(Port 8000, Summary-Only)"]
        RuleEngine["Deterministic Rule Engine\n(Quality, Asymmetry, Regional Indices)"]
        Gemini["Google Gemini API\n(gemini-3.6-flash, Consent-Gated)"]
    end

    Isolate -->|50 Hz Frames| SC
    HW -.->|Future BLE| SC
    SC --> DB
    SC --> UI
    DB --> Analytics
    Analytics --> UI
    Analytics --> Export
    UI -.->|Consent-Gated Summary Only| API
    API --> RuleEngine
    RuleEngine -.->|Consent-Gated| Gemini
```

### 1. High-Frequency 50 Hz Background Acquisition
- **Dedicated Dart Isolate:** Frame generation and sampling run in a separate background Dart isolate (`SimulatedSensorDataSource`), completely decoupled from the Flutter UI thread.
- **Physical Device Proven:** Verified on a physical Android device (Motorola Moto G57 Power) at an active 49.95+ Hz sampling rate with zero frame drops over continuous multi-minute recordings.
- **Pipeline Diagnostics:** Frame-by-frame timestamps, monotonic sequence numbers, timing interval statistics (mean, median, min, max), and pipeline counters (`framesReceived`, `framesAccepted`, `framesPersisted`).

### 2. Biomechanical Analytics & Centre-of-Load (CoL)
- **Eight Canonical Anatomical Zones:** Heel Medial, Heel Lateral, Midfoot Lateral, Metatarsal Head 1 (MTH1), MTH2–3, MTH5, Big Toe, and Toes 2–4.
- **Realistic Anatomical Foot Map:** Renders an anatomical foot silhouette with distinct toes, smooth radial-gradient plantar pressure heat-map, and live/summary pressure values in kilopascals (kPa).
- **Physical Unit Calibration (kPa):** Internal 0–100 load indices are converted to kilopascals via `mobile/lib/utils/pressure_units.dart` (`100 index = 400 kPa`, matching literature peak walking pressures ~410 kPa).
- **Centre-of-Load Engine (`CentreOfLoadService`):** Calculates instantaneous 2D centroids in anatomically oriented foot space ($x, y \in [0, 1]$). Total load thresholding ($< 5.0$) filters out swing and unloaded phases to prevent noise amplification.
- **Trajectory Visualizations:** Renders session-wide progression, individual detected gait cycles, and cycle-averaged stance-phase CoL paths with clear start (heel-strike) and end (toe-off) markers.
- **Gait Phase Breakdown:** Estimates stance phase durations (loading, stance, unloading) using a single-peak load model.

### 3. Personal Baseline & Longitudinal Trends
- **Personal Baseline Engine (`PersonalBaselineService`):** Establishes an individual's normative profile after recording at least 5 valid sessions ($\ge 30$ seconds, valid samples).
- **Z-Score & Deviation Detection:** Computes per-zone mean load, standard deviation, minimum, maximum, and variability to highlight asymmetric loading or shifts over time.
- **Longitudinal Trend Chart (`LongitudinalTrendChart`):** Visualizes historical metric trajectories (mean load, estimated cadence, stance duration, step variability) across historical sessions with selectable time windows (7 days, 30 days, 90 days, all).

### 4. Interactive Session Replay & Comparison
- **Frame-by-Frame Historical Replay (`SessionReplayController`):** Interactive scrubber, play/pause controls, frame stepping, playback speed selector (0.5x, 1x, 2x), and synchronized instantaneous Centre-of-Load rendering.
- **Dedicated Session Comparison (`SessionComparisonScreen`):** Side-by-side differential analysis between any two recorded sessions, displaying absolute and percentage differences, regional loading shifts (rearfoot, midfoot, forefoot), and baseline comparison.

### 5. Canonical Data Export
- **Export Engine (`SessionExportService`):** Generates research-grade, canonical CSV and formatted JSON files directly to device storage or native share sheets.
- **Diagnostics Preservation:** Exports include exact frame timestamps, sequence numbers, pipeline diagnostics, observed frequencies, and sampling interval statistics matching internal calculations.

### 6. Optional AI Explanations
- **Privacy-Preserving Architecture:** Zero raw frames or PII leave the device. Only high-level session summary metrics are transmitted to the backend.
- **Consent-Gated:** Separate explicit consent required for local backend analysis and external Gemini cloud explanations.
- **Stable Integration:** Powered by Google Gemini Developer API using the official Google GenAI SDK (`gemini-3.6-flash`). Rejects physical data and non-simulated sessions in this phase.

---

## Status: What is Implemented vs Placeholder vs Future

| System Component | Implementation Status | Technical Details |
| :--- | :--- | :--- |
| **Simulated 8-Zone Acquisition** | **Fully Implemented** | Dedicated background isolate, 50 Hz timer, 8-zone biomechanical waveform. |
| **Mobile UI & Dashboards** | **Fully Implemented** | Flutter Material 3, Dark/Light modes, responsive across 360–800 dp viewports. |
| **Local SQLite Persistence** | **Fully Implemented** | SQLite schema v3 (`sessions` with diagnostics JSON, `frames` with sequence index). |
| **Biomechanical Analytics** | **Fully Implemented** | CentreOfLoadService, gait phase breakdown, cadence, and step detection. |
| **Personal Baseline Service** | **Fully Implemented** | 5-session requirement, Z-score computation, regional load distribution. |
| **Historical Session Replay** | **Fully Implemented** | Scrubbable timeline, 0.5x/1x/2x speeds, instantaneous CoL visualization. |
| **Session Comparison & Trends** | **Fully Implemented** | Dual-session differential comparison, multi-session longitudinal trend charts. |
| **CSV & JSON Export** | **Fully Implemented** | Android platform channel (share/save), canonical timestamps, pipeline diagnostics. |
| **FastAPI Backend & Rule Engine**| **Fully Implemented** | Local REST API, summary validation, deterministic rule-based gait insights. |
| **Gemini AI Explanations** | **Fully Implemented (Optional)**| Google GenAI SDK, `gemini-3.6-flash`, strict double consent, simulated data only. |
| **Machine Learning Model** | *Placeholder* | `/api/v1/models/status` reports rule engine baseline; pending real clinical datasets. |
| **ESP32 Firmware (Bench Raw)** | *Implemented (Bench Only)* | PlatformIO C++ firmware reads CD74HC4067 mux over USB serial ADC codes. |
| **BLE Physical Insole Streaming**| *Future Integration* | Custom BLE GATT profile, ATT MTU negotiation, packet loss recovery. |

---

## Technology Stack

### Mobile Client (`mobile/`)
- **Framework:** [Flutter](https://flutter.dev) (SDK ^3.13.5, Dart ^3.13.5)
- **Architecture:** Controller/Repository pattern with `ChangeNotifier` state management
- **Local Database:** [sqflite](https://pub.dev/packages/sqflite) v2.4+ (SQLite Schema v3)
- **Networking:** [http](https://pub.dev/packages/http) v1.6+
- **Platform Integration:** Android MethodChannel for native file sharing and Scoped Storage file saving

### Backend Service (`backend/`)
- **Framework:** [FastAPI](https://fastapi.tiangolo.com) v0.128+ running on [Uvicorn](https://www.uvicorn.org)
- **Validation & Schemas:** [Pydantic](https://docs.pydantic.dev) v2.12+
- **Generative AI:** Google GenAI SDK (`google-genai` v2.3+) connecting to `gemini-3.6-flash`
- **Environment Management:** `python-dotenv` with strict `.env` isolation

### Machine Learning & Data Science (`ml/`)
- **Scientific Computing:** [NumPy](https://numpy.org), [SciPy](https://scipy.org), [Pandas](https://pandas.pydata.org)
- **Model Framework:** [Scikit-learn](https://scikit-learn.org), [Joblib](https://joblib.readthedocs.io)

### Hardware & Firmware (`firmware/`)
- **Platform:** [PlatformIO](https://platformio.org) on Espressif ESP32 / ESP32-S3
- **Sensors:** 8 Velostat pressure-divider circuits routed via CD74HC4067 16-channel analog multiplexer

---

## Repository Directory Overview

```text
SmartSol/
├── backend/                       # FastAPI local backend & Gemini integration
│   ├── app/
│   │   ├── api/routes.py          # API endpoints (/health, /analyze-session, /ai/*)
│   │   ├── core/config.py         # App configuration & environment loader
│   │   ├── schemas/               # Pydantic data contracts (session, report, gemini)
│   │   └── services/              # Rule engine analysis & Gemini client
│   ├── examples/                  # Validated JSON session payload samples
│   ├── tests/                     # Pytest suite for API endpoints & Gemini integration
│   ├── .env.example               # Template for environment variables (copy to .env)
│   └── requirements.txt           # Python dependencies (FastAPI, GenAI, SciPy, etc.)
│
├── docs/                          # Architecture & developer documentation
│   ├── architecture.md            # Comprehensive system & data-flow architecture
│   ├── setup.md                   # Complete local developer setup & build guide
│   ├── gemini-setup.md            # Gemini API setup, safety & consent boundaries
│   ├── backend-ml-contract.md     # Session summary API data contract
│   ├── kicad-schematic-integration.md # Hardware wiring & sensor mux mappings
│   └── phase-1-validation.md      # ESP32 serial ADC verification record
│
├── firmware/                      # ESP32 PlatformIO bench-testing firmware
│   ├── include/board_config.h     # GPIO pin definitions for CD74HC4067 mux
│   ├── src/main.cpp               # 8-channel ADC acquisition & serial framing
│   └── platformio.ini             # PlatformIO build configuration
│
├── ml/                            # Machine learning feature extraction & validation
│   ├── src/smartsol_ml/           # ML package (dataset, features, training)
│   └── tests/test_pipeline.py     # Unit tests for ML dataset, features & split
│
├── mobile/                        # Flutter Android application
│   ├── android/                   # Android native project (permissions, launcher, channels)
│   ├── lib/
│   │   ├── app.dart               # SmartSolApp entry widget & theme routing
│   │   ├── main.dart              # Application bootstrap & dependency injection
│   │   ├── controllers/           # SessionController (acquisition & buffering)
│   │   ├── models/                # Domain models (SensorFrame, WalkingSession, Metrics)
│   │   ├── repositories/          # SessionRepository abstraction
│   │   ├── screens/               # App screens (Home, Live, Summary, History, Replay, Compare)
│   │   ├── services/              # CentreOfLoadService, SQLite, Export, Baseline, Gateway
│   │   ├── theme/                 # AppTheme & SemanticColors (Light & Dark)
│   │   └── widgets/               # FootPressureMap, GaitPhaseCard, TrendChart, etc.
│   ├── test/                      # Comprehensive Flutter unit & widget tests (19 files)
│   └── pubspec.yaml               # Flutter package configuration & dependencies
│
├── .gitignore                     # Git exclusion rules (protects .env, builds, databases)
└── README.md                      # Project overview (this file)
```

---

## Known Limitations

1. **Simulated Normalized Load Indices:** All sensor readings in the mobile app are simulated indices on a 0–100 scale. They are **not** physical pressure in kilopascals (kPa).
2. **Estimated Centre-of-Load (CoL):** The 2D CoL trajectory is calculated as a weighted spatial centroid of the eight discrete sensor positions. It is an approximation and must not be confused with laboratory force-plate Centre of Pressure (CoP).
3. **Single-Peak Gait Model:** The current gait analysis algorithm identifies stance phases from gross loading profiles using a single-peak heuristic. Independent mid-stance flat-foot phases are not separately segmented.
4. **No Clinically Validated ML Model:** The machine learning module currently provides feature extraction and rule-based evaluation. No clinical prediction model has been trained or validated.
5. **Personal Baseline Requirement:** The personal baseline requires a minimum of 5 valid sessions ($\ge 30$ seconds each) to establish a statistically meaningful average.
6. **Hardware BLE Integration:** Physical sensor streaming over Bluetooth Low Energy (BLE) is currently in bench-prototype testing and is not yet integrated into the mobile application.

---

## Quick Start & Developer Guides

- **Full Setup & Build Guide:** See [`docs/setup.md`](docs/setup.md) for step-by-step instructions on configuring Flutter, Android SDK, Python virtual environments, and deploying to a device.
- **System Architecture:** Detailed data flow, isolate concurrency, and SQLite schema documentation is in [`docs/architecture.md`](docs/architecture.md).
- **Gemini AI Configuration:** Cloud AI setup, consent boundaries, and model configuration are detailed in [`docs/gemini-setup.md`](docs/gemini-setup.md).
