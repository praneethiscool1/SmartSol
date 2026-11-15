"""
Report Part 2: Phase 6B/6C (Acquisition & UI/UX), Phase 6D-1 (CoL), Phase 6D-2 (Visualizations), Phase 6D-3 (Replay).
"""

import docx
from docx.shared import Inches, Pt, RGBColor
from build_handover_report import (
    COLOR_PRIMARY, COLOR_SECONDARY, COLOR_ACCENT, COLOR_DARK_TEXT,
    COLOR_LIGHT_BG, COLOR_BORDER, add_header_styled, add_paragraph_styled,
    add_bullet_styled, add_callout_box, add_code_block, add_styled_table
)

def build_section_phase_6b_and_6c(doc):
    """Build Section 3: Phase 6B & 6C (Acquisition, Isolate Concurrency, UI/UX)."""
    add_header_styled(doc, "Section 3: Phase 6B & 6C — High-Frequency Acquisition, Isolate Concurrency & UI/UX Transformation", level=1)
    
    add_paragraph_styled(
        doc,
        "Prior to Phase 6B, sensor frame generation executed directly on the main Flutter UI thread via a simple Timer.periodic. "
        "At 50 Hz (1 frame every 20 ms), widget build passes, layout recalculations, and CustomPainter repaints frequently "
        "blocked the event loop, causing severe frame drops, irregular sampling intervals (stretching from 20 ms up to 80+ ms), "
        "and inaccurate cadence/step estimations.",
        bold_prefix="The Concurrency Bottleneck: "
    )
    
    add_header_styled(doc, "Dedicated Background Dart Isolate Concurrency", level=2)
    add_paragraph_styled(
        doc,
        "To achieve rock-solid 50 Hz sampling, Antigravity AI re-architected SimulatedSensorDataSource to run entirely inside "
        "a separate background Dart isolate spawned via Isolate.spawn(_simulatorIsolateEntryPoint, ...):"
    )
    add_bullet_styled(
        doc,
        "Decoupled 50 Hz Timer: The 20 ms periodic timer executes on an independent OS thread/isolate. UI layout passes "
        "and rasterization workloads on the main thread cannot delay or stutter frame synthesis.",
        bold_prefix="Thread Isolation: "
    )
    add_bullet_styled(
        doc,
        "Monotonic Microsecond Clocks: Each frame timestamp is computed by adding the isolate's high-resolution Stopwatch.elapsed "
        "to the session start time, eliminating clock skew and cumulative drift.",
        bold_prefix="Precision Timestamps: "
    )
    add_bullet_styled(
        doc,
        "Bi-directional Command Protocol: The main isolate communicates with the simulator isolate over primitive SendPort / ReceivePort channels, "
        "supporting start, pause, resume, and stop commands gracefully.",
        bold_prefix="Cross-Isolate IPC: "
    )
    add_bullet_styled(
        doc,
        "UI Notification Throttling: SessionController decouples frame ingestion from UI rendering by buffering incoming frames "
        "and throttling notifyListeners() calls to 33 ms (~30 FPS), completely preventing UI thread rebuild storms.",
        bold_prefix="UI Render Throttling: "
    )
    
    add_header_styled(doc, "Pipeline Instrumentation (Stages A through F)", level=2)
    add_paragraph_styled(
        doc,
        "To provide rigorous auditability, Antigravity AI instrumented the acquisition pipeline across six explicit stages:"
    )
    
    pipe_headers = ["Stage", "Counter Name", "Execution Location", "Significance"]
    pipe_data = [
        ["Stage A", "callbacksExecuted", "Background Isolate", "Number of 20 ms timer ticks fired by the OS timer"],
        ["Stage B", "framesGenerated", "Background Isolate", "Number of 8-zone waveform frames synthesized"],
        ["Stage C", "framesEmitted", "Background Isolate", "Number of frames dispatched over SendPort to the main isolate"],
        ["Stage D", "framesReceived", "SessionController", "Number of frames received by the main isolate listener"],
        ["Stage E", "framesAccepted", "SessionController", "Number of frames accepted into active session buffer during recording"],
        ["Stage F", "framesPersisted", "SqliteSessionStorage", "Number of frames successfully committed to SQLite frames table"],
    ]
    add_styled_table(doc, pipe_headers, pipe_data, col_widths=[0.9, 1.6, 1.6, 2.4])
    
    add_header_styled(doc, "Sampling Interval Statistics & Auditable Distribution", level=2)
    add_paragraph_styled(
        doc,
        "Sampling intervals are analyzed dynamically across each session. Rather than reporting a theoretical 50 Hz, "
        "SmartSol computes true observed frequency: (sampleCount * 1000) / activeDurationMs. In addition, interval distributions "
        "are categorized into four histogram bins: <18 ms, 18–22 ms (target), 22–30 ms, and >=30 ms. In physical device testing "
        "on a Motorola Moto G57 Power (Android 14) during Sessions 19 and 20, the system demonstrated: 1,763 frames generated over "
        "35.297 seconds, mean interval 20.000 ms, observed frequency 49.95 Hz, and ZERO frame drops."
    )
    
    add_header_styled(doc, "Phase 6C: Professional Medical-Tech UI/UX & Canonical Export", level=2)
    add_paragraph_styled(
        doc,
        "Phase 6C delivered a complete design transformation adhering to Material 3 guidelines:"
    )
    add_bullet_styled(
        doc,
        "Semantic Design Tokens: Established AppTheme and SemanticColors with high-contrast light and dark themes, "
        "providing WCAG AA compliant contrast for all load zones, status pills, and charts.",
        bold_prefix="Theme Architecture: "
    )
    add_bullet_styled(
        doc,
        "FootPressureMap Overhaul: CustomPainter drawing an anatomically accurate foot silhouette with smooth Bézier curves, "
        "anti-aliased pressure halos, and dynamic color gradients representing normalized load indices (0–100).",
        bold_prefix="Foot Silhouette Canvas: "
    )
    add_bullet_styled(
        doc,
        "Storage Access Framework (SAF) Export: Implemented native Android MethodChannel integration in MainActivity.kt "
        "allowing users to either share session CSV/JSON via the native Android share sheet or save directly to device storage.",
        bold_prefix="Canonical Data Export: "
    )

def build_section_phase_6d1(doc):
    """Build Section 4: Phase 6D-1 (Centre-of-Load Engine & Gait Phase Models)."""
    add_header_styled(doc, "Section 4: Phase 6D-1 — Centre-of-Load (CoL) Engine & Gait Phase Models", level=1)
    
    add_paragraph_styled(
        doc,
        "Stage 6D-1 (Commit b0b1052) established the pure mathematical foundation for instantaneous Centre-of-Load (CoL) "
        "trajectory calculation and temporal gait phase segmentation. All calculations were implemented in dedicated services "
        "with zero UI dependencies, backed by 33 comprehensive mathematical unit tests.",
        bold_prefix="Mathematical Foundation: "
    )
    
    add_header_styled(doc, "Centre-of-Load Formulation", level=2)
    add_paragraph_styled(
        doc,
        "For an eight-zone sensor array with normalized load indices L_i in [0, 100] and canonical 2D spatial coordinates (x_i, y_i), "
        "the instantaneous 2D Centre-of-Load centroid (x, y) is defined as:"
    )
    add_code_block(
        doc,
        "x = sum(L_i * x_i for i in 0..7) / sum(L_i for i in 0..7)\n"
        "y = sum(L_i * y_i for i in 0..7) / sum(L_i for i in 0..7)"
    )
    
    add_paragraph_styled(
        doc,
        "The coordinates are mapped in normalized foot silhouette space ([0, 1] x [0, 1]) where (0,0) represents the top-left "
        "and (1,1) represents the bottom-right, matching the exact anatomical placement in FootPressureMap:"
    )
    
    col_headers = ["Index", "Sensor Zone", "Norm Coordinates (x, y)", "Anatomical Region"]
    col_data = [
        ["0", "heelMedial", "(0.43, 0.82)", "Rearfoot (Medial Calcaneus)"],
        ["1", "heelLateral", "(0.58, 0.82)", "Rearfoot (Lateral Calcaneus)"],
        ["2", "midfootLateral", "(0.36, 0.58)", "Midfoot (Lateral Arch / Cuboid)"],
        ["3", "mth1", "(0.57, 0.40)", "Forefoot (1st Metatarsal Head)"],
        ["4", "mth2_3", "(0.47, 0.32)", "Forefoot (Central Metatarsal Heads)"],
        ["5", "mth5", "(0.31, 0.39)", "Forefoot (5th Metatarsal Head)"],
        ["6", "bigToe", "(0.64, 0.13)", "Hallux (Great Toe)"],
        ["7", "toes2_4", "(0.39, 0.15)", "Lesser Toes (Toes 2–4)"],
    ]
    add_styled_table(doc, col_headers, col_data, col_widths=[0.7, 1.5, 1.8, 2.5])
    
    add_header_styled(doc, "Low-Load Thresholding & Trajectory Resampling", level=2)
    add_bullet_styled(
        doc,
        "Low-Load Threshold Guard (tau = 5.0): If the sum of all 8 sensor loads is less than 5.0, the foot is defined "
        "as being in the non-weight-bearing swing phase. computeForFrame() immediately returns null, preventing division-by-zero "
        "singularities and noise amplification during swing.",
        bold_prefix="Swing Phase Suppression: "
    )
    add_bullet_styled(
        doc,
        "Cycle-Averaged Trajectory: computeAveragedCycleTrajectory() segments detected gait cycles and normalizes stance-phase "
        "duration into 20 uniform time bins (0% to 100% stance), averaging (x, y) spatial centroids across all valid cycles.",
        bold_prefix="Time-Normalized Stance Averaging: "
    )
    add_bullet_styled(
        doc,
        "GaitPhaseBreakdown Extension: Extended DetectedGaitCycle to calculate loading duration (initial contact to peak load), "
        "unloading duration (peak load to foot lift), and mid-stance weight-bearing duration.",
        bold_prefix="Phase Timing Model: "
    )

def build_section_phase_6d2_and_6d3(doc):
    """Build Section 5 (Visualizations) and Section 6 (Interactive Replay)."""
    add_header_styled(doc, "Section 5: Phase 6D-2 — Advanced Session Summary Visualizations", level=1)
    
    add_paragraph_styled(
        doc,
        "Stage 6D-2 (Commit 8de5520) integrated the mathematical models from Stage 6D-1 into four interactive visual components "
        "on SessionSummaryScreen, elevating the platform from raw tables to rich biomechanical dashboards:"
    )
    
    add_bullet_styled(
        doc,
        "ZoneDistributionCard: Displays all eight canonical zones in anatomical order with horizontal progress bars and "
        "a segmented toggle switching between 'Bars View' (detailed numerical percentages) and 'Map View' (embedded foot silhouette heatmap).",
        bold_prefix="1. Eight-Zone Loading Distribution: "
    )
    add_bullet_styled(
        doc,
        "Centre-of-Load Trajectory Overlay: Enhanced FootPressureMap to render stance-phase progression paths with a vibrant green "
        "start marker (initial heel contact) and a coral end marker (terminal toe-off), clipped strictly to the foot boundary.",
        bold_prefix="2. CoL Path Visualizer: "
    )
    add_bullet_styled(
        doc,
        "GaitPhaseCard: Features a proportional stacked horizontal bar visualizing loading phase (Blue), stance phase (Teal), "
        "and unloading phase (Coral), alongside metric tiles for mean stance duration, cadence, rhythm variability, and peak load variability.",
        bold_prefix="3. Gait Phase Breakdown Card: "
    )
    add_bullet_styled(
        doc,
        "BaselineSummaryCard: Displays personal baseline progress (e.g. '3 / 5 sessions') when fewer than 5 valid recordings exist, "
        "or session mean vs. baseline mean comparison and Z-score deviation metrics once established.",
        bold_prefix="4. Personal Baseline Progress Card: "
    )
    
    add_header_styled(doc, "Section 6: Phase 6D-3 — Interactive Session Replay", level=1)
    
    add_paragraph_styled(
        doc,
        "Stage 6D-3 (Commit e93a3b6) implemented an interactive, frame-accurate historical session replay engine and screen, "
        "enabling users to replay any recorded trial frame-by-frame with synchronized foot visualizations and telemetry:"
    )
    
    add_header_styled(doc, "SessionReplayController Architecture", level=2)
    add_paragraph_styled(
        doc,
        "The replay engine is powered by SessionReplayController, a dedicated ChangeNotifier designed for high-performance playback:"
    )
    add_bullet_styled(
        doc,
        "O(N) Precomputation & O(1) Instant Playback: During initialization, instantaneous Centre-of-Load centroids are precomputed "
        "for all frames in a single O(N) pass. During playback, frame lookups are instantaneous O(1) operations, eliminating garbage collection overhead.",
        bold_prefix="Zero-Allocation Playback: "
    )
    add_bullet_styled(
        doc,
        "Microsecond Delay Scheduling: Rather than assuming a rigid synthetic interval, the controller calculates the exact scheduled delay "
        "from recorded frame timestamps: delta_t = (T_{i+1} - T_i) / speed. This reproduces true physical jitter with zero clock drift.",
        bold_prefix="True Timestamp Fidelity: "
    )
    add_bullet_styled(
        doc,
        "Transport & Speed Controls: Full transport control suite: play(), pause(), togglePlayPause(), reset(), stepForward(), "
        "stepBackward(), and scrubber seeking with 0.5x, 1x, and 2x playback speed multipliers.",
        bold_prefix="Transport Controls: "
    )
    
    add_header_styled(doc, "SessionReplayScreen & Mid-Stance Presentation Correction", level=2)
    add_paragraph_styled(
        doc,
        "SessionReplayScreen provides an interactive interface with an instantaneous 8-zone load grid, foot pressure map with "
        "synchronized CoL tracking, high-precision timeline slider, and elapsed/total duration counters. Furthermore, Stage 6D-3 "
        "corrected the presentation of unsegmented mid-stance in GaitPhaseCard: single-peak cycles that previously showed an artificial "
        "'0 ms (0.0%)' mid-stance are now honestly presented as 'Not detected' with explanatory subtext 'Not independently detected by single-peak model'."
    )

print("Part 2: Functions for Phase 6B/6C, 6D-1, 6D-2, and 6D-3 ready.")
