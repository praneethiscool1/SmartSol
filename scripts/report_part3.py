"""
Report Part 3: Phase 6D-4 (Comparison & Trends), Phase 6E (Audit, Polish, Docs, Acceptance), Session 21 Investigation.
"""

import docx
from docx.shared import Inches, Pt, RGBColor
from build_handover_report import (
    COLOR_PRIMARY, COLOR_SECONDARY, COLOR_ACCENT, COLOR_DARK_TEXT,
    COLOR_LIGHT_BG, COLOR_BORDER, add_header_styled, add_paragraph_styled,
    add_bullet_styled, add_callout_box, add_code_block, add_styled_table
)

def build_section_phase_6d4(doc):
    """Build Section 7: Phase 6D-4 (Session Comparison & Longitudinal Trends)."""
    add_header_styled(doc, "Section 7: Phase 6D-4 — Session Comparison & Longitudinal Trends", level=1)
    
    add_paragraph_styled(
        doc,
        "Stage 6D-4 (Commit 152665f) implemented comprehensive pairwise session comparison and longitudinal trend analytics across historical sessions, "
        "replacing the rudimentary 3-metric dialog in HistoryScreen with a dedicated screen and charting components:",
        bold_prefix="Longitudinal Analytics: "
    )
    
    add_header_styled(doc, "Dedicated SessionComparisonScreen", level=2)
    add_bullet_styled(
        doc,
        "Automatic Chronological Sorting: Automatically categorizes selected sessions into 'Older' and 'Newer' regardless of selection order.",
        bold_prefix="Chronological Ordering: "
    )
    add_bullet_styled(
        doc,
        "Incompatible Modality Warning: Prominently warns users when comparing simulated demonstration data with physical sensor data, "
        "clarifying that differences reflect sensing modalities rather than biomechanical shifts.",
        bold_prefix="Modality Guard: "
    )
    add_bullet_styled(
        doc,
        "Session Overview & Deltas: Side-by-side comparison of active duration, sample frames, step counts, cadence, and mean load index, "
        "with absolute difference (Delta) and percentage shift (%Delta). Safe division logic gracefully reports 'N/A' when baseline is zero.",
        bold_prefix="Comparative Overview: "
    )
    add_bullet_styled(
        doc,
        "Eight-Zone Paired Comparison Bars: Paired horizontal progress bars (Older = primary color, Newer = tertiary/accent color) "
        "evaluating all eight zones in canonical order.",
        bold_prefix="Zone-by-Zone Loading: "
    )
    add_bullet_styled(
        doc,
        "Regional & Gait Pattern Shifts: Evaluates Rearfoot, Midfoot, and Forefoot aggregate indices, alongside stance durations, "
        "loading/unloading times, step rhythm variability, and peak load variability.",
        bold_prefix="Regional & Gait Comparison: "
    )
    add_bullet_styled(
        doc,
        "Personal Baseline Reference Context: When >=5 valid sessions exist, plots personal baseline mean (mu) and standard deviation (sigma) "
        "with +/-1 SD and +/-2 SD reference bands, alongside each session's Z-score (z = (x - mu) / sigma).",
        bold_prefix="Baseline Z-Score Evaluation: "
    )
    
    add_header_styled(doc, "LongitudinalTrendChart & HistoryScreen Summary", level=2)
    add_paragraph_styled(
        doc,
        "Integrated LongitudinalTrendChart into InsightsScreen, providing a chronological multi-session time-series chart with a segmented metric selector "
        "(Mean Load Index, Cadence, Stance Duration). Missing metrics are plotted as distinct hollow markers without misleading interpolations. "
        "Additionally, HistoryScreen was enhanced with an aggregate historical statistics card summarizing total recorded sessions, cumulative active duration, "
        "historical average cadence, and baseline establishment status."
    )

def build_section_phase_6e(doc):
    """Build Section 8: Phase 6E-1, 6E-2, and 6E-3 (Product Completion, Polish, Docs, Acceptance)."""
    add_header_styled(doc, "Section 8: Phase 6E — Product Completion Audit & Acceptance", level=1)
    
    add_paragraph_styled(
        doc,
        "Phase 6E executed a comprehensive product-readiness audit, final user-facing polish, documentation modernization, and formal software acceptance:"
    )
    
    add_header_styled(doc, "Stage 6E-1: UI Polish & Terminology Consistency (Commit 1058578)", level=2)
    add_bullet_styled(
        doc,
        "Android Launcher Application Name: Updated android:label in AndroidManifest.xml from 'smartsol_mobile' to 'SmartSol', "
        "ensuring a professional launcher identity on mobile home screens without modifying package IDs or build namespaces.",
        bold_prefix="App Launcher Branding: "
    )
    add_bullet_styled(
        doc,
        "User-Facing Terminology Alignment: Audited user-visible text to replace misleading uses of 'pressure' with accurate load monitoring terminology: "
        "'Precision gait & plantar load monitoring' on HomeScreen, 'Live plantar load map' on LiveSessionScreen, and 'Plantar Load & CoL Tracking' on SessionSummaryScreen.",
        bold_prefix="Terminology Harmonization: "
    )
    add_bullet_styled(
        doc,
        "Session Comparison Shortcut: Added an AppBar action and an action button row shortcut on SessionSummaryScreen, allowing users "
        "to open a modal bottom sheet picker and compare the current session directly against any prior trial.",
        bold_prefix="Comparison Discovery: "
    )
    
    add_header_styled(doc, "Stage 6E-2: Documentation Modernization & Developer Setup Guide (Commit a0198bf)", level=2)
    add_paragraph_styled(
        doc,
        "Modernized the entire repository documentation suite to accurately reflect the completed Phase 6 system:"
    )
    add_bullet_styled(
        doc,
        "Root README.md: Completely rewritten to explain platform capabilities, architecture diagrams, implementation status table (implemented vs placeholder vs future), and limitations.",
        bold_prefix="README Modernization: "
    )
    add_bullet_styled(
        doc,
        "docs/architecture.md: Created a canonical technical specification detailing the 50 Hz background isolate, SessionController pipeline, SQLite schema v3, and analytics engines.",
        bold_prefix="System Architecture Spec: "
    )
    add_bullet_styled(
        doc,
        "docs/setup.md: Authored a step-by-step developer installation guide covering Python virtualenv setup, FastAPI server configuration, Android ADB reverse port forwarding, pytest execution, and APK compilation.",
        bold_prefix="Reproducible Setup Guide: "
    )
    add_bullet_styled(
        doc,
        "docs/gemini-setup.md: Detailed Google GenAI SDK configuration, gemini-3.6-flash settings, store=false retention policy, and privacy boundaries.",
        bold_prefix="Gemini Security Reference: "
    )
    
    add_header_styled(doc, "Stage 6E-3: Final Software Verification & Acceptance", level=2)
    add_paragraph_styled(
        doc,
        "Stage 6E-3 performed full verification across all subsystems: 138/138 Flutter tests passed across 19 suites, 17/17 pytest tests passed, "
        "flutter analyze completed with zero issues, and an Android debug APK (224.1 MB) was compiled with verified ARM64-v8a ABI inclusion. "
        "Formal software acceptance was declared, confirming readiness for physical device acceptance testing."
    )

def build_section_session_21_investigation(doc):
    """Build Section 9: Deep-Dive Investigation — Session 21 Pipeline Diagnostics Counter Anomaly."""
    add_header_styled(doc, "Section 9: Deep-Dive Investigation — Session 21 Pipeline Counters", level=1)
    
    add_paragraph_styled(
        doc,
        "During physical-device acceptance testing on a Motorola Moto G57 Power, Session 21 reported a pipeline diagnostics inconsistency:"
    )
    
    s21_headers = ["Diagnostics Counter", "Reported Count", "Pipeline Stage"]
    s21_data = [
        ["callbacksExecuted", "1,646", "Stage A (Background Isolate Timer)"],
        ["framesGenerated", "1,646", "Stage B (Background Isolate Waveform)"],
        ["framesEmitted", "1,646", "Stage C (Cross-Isolate SendPort)"],
        ["framesReceived", "1,646", "Stage D (SessionController Listener)"],
        ["framesAccepted", "1,645", "Stage E (Active Session Buffer)"],
        ["framesPersisted", "1,645", "Stage F (SQLite frames Table)"],
        ["Sequence Numbers", "0 through 1,644", "Continuous monotonic integers (1,645 frames)"],
        ["has_dropped_frames", "false", "Pipeline Evaluation Formula"],
    ]
    add_styled_table(doc, s21_headers, s21_data, col_widths=[2.0, 1.5, 3.0])
    
    add_header_styled(doc, "The Investigation & Root Cause Confirmation", level=2)
    add_paragraph_styled(
        doc,
        "The user requested an investigation into why generated/emitted/received counters were 1,646 while accepted/persisted counters were 1,645, "
        "and whether any data was lost. Antigravity AI performed an exhaustive inspection of the asynchronous cross-isolate lifecycle teardown sequence:"
    )
    
    add_bullet_styled(
        doc,
        "Session Stop Trigger: When the user tapped 'Stop & save', SessionController.stop() synchronously stopped active duration stopwatch "
        "(_activeStopwatch.stop()) and updated _phase = SessionPhase.saving.",
        bold_prefix="1. Synchronous Stop State: "
    )
    add_bullet_styled(
        doc,
        "Asynchronous IPC Cancellation: Concurrently, _sensorSource.stop() dispatched an asynchronous command across the isolate port "
        "instructing the background isolate to cancel Timer.periodic.",
        bold_prefix="2. Isolate Stop Handshake: "
    )
    add_bullet_styled(
        doc,
        "The Trailing 1,646th Tick: Due to normal inter-isolate IPC latency, the background isolate's 50 Hz timer fired its 1,646th tick "
        "(synthesizing sequence 1645) immediately before processing the stop command. The frame was dispatched across the port.",
        bold_prefix="3. The Trailing Tick: "
    )
    add_bullet_styled(
        doc,
        "Receipt and Intentional Rejection: SessionController._onFrame received the frame (Stage D, incrementing framesReceived to 1,646). "
        "Line 310 evaluated: if (_phase != SessionPhase.recording) return;. Because _phase was already SessionPhase.saving, the post-session frame "
        "was safely rejected from entering the session recording buffer.",
        bold_prefix="4. Intentional Boundary Gate: "
    )
    add_bullet_styled(
        doc,
        "Correct Dropped Frames Evaluation: hasDroppedFrames evaluates (framesEmitted > framesReceived || framesAccepted > framesPersisted). "
        "Because 1646 == 1646 and 1645 == 1645, hasDroppedFrames correctly reported false. Zero frames were lost in transit or storage.",
        bold_prefix="5. Dropped Frames Formula: "
    )
    
    add_callout_box(
        doc,
        "Why Rejecting the Trailing Frame is Essential for Biomechanical Accuracy",
        "If SessionController had accepted the 1,646th frame: (1) Its timestamp would have exceeded the session's recorded end time, "
        "violating trial boundary integrity; (2) Including a frame generated outside active duration would artificially distort the true "
        "observed frequency calculation: (sampleCount * 1000) / activeDurationMs; (3) Post-stop frames represent hardware cooldown artifacts, "
        "not participant walking steps. To codify this behavior, Antigravity AI added comprehensive regression tests in "
        "sampling_rate_pipeline_test.dart and documented the handshake in architecture.md (Commit 66e58f7).",
        box_type="success"
    )

print("Part 3: Functions for Phase 6D-4, Phase 6E, and Session 21 Investigation ready.")
