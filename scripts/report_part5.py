"""
Report Part 5: Phase 6F — Plantar Pressure (kPa) Calibration, Anatomical Foot Map Overhaul,
Bilateral Cadence Calculation & Final Acceptance.
"""

import docx
from docx.shared import Inches, Pt, RGBColor
from build_handover_report import (
    COLOR_PRIMARY, COLOR_SECONDARY, COLOR_ACCENT, COLOR_DARK_TEXT,
    COLOR_LIGHT_BG, COLOR_BORDER, COLOR_CALLOUT_BG_BLUE, COLOR_CALLOUT_BORDER_BLUE,
    COLOR_CALLOUT_BG_GREEN, COLOR_CALLOUT_BORDER_GREEN,
    add_header_styled, add_paragraph_styled, add_bullet_styled,
    add_callout_box, add_code_block, add_styled_table
)

def build_section_kpa_rework_and_anatomical_map(doc):
    """Build Section 14: Plantar Pressure (kPa) Calibration & Anatomical Foot Map Overhaul."""
    add_header_styled(doc, "Section 14: Plantar Pressure (kPa) Calibration & Anatomical Overhaul", level=1)
    
    add_paragraph_styled(
        doc,
        "Following feedback that the prototype's abstract '0–100 load index' was detached from real biomechanical "
        "and podiatric conventions, a major system-wide overhaul was executed to introduce calibrated kilopascals (kPa) "
        "across all user-facing displays, alongside a complete anatomical redesign of the plantar pressure map.",
        bold_prefix="Overview & Clinical Motivation: "
    )
    
    add_header_styled(doc, "Physical Pressure Calibration Layer (100 index = 400 kPa)", level=2)
    add_paragraph_styled(
        doc,
        "A critical architectural requirement was preserving database schema version 3, SQLite records, backend "
        "JSON contracts, and ML validators without breaking schema changes. This was achieved by establishing an "
        "explicit presentation-layer calibration contract: the internal storage remains normalized 0.0–100.0, "
        "while mobile presentation layers convert values using a dedicated utility (mobile/lib/utils/pressure_units.dart):",
        bold_prefix="Dual-Scale Architecture: "
    )
    
    add_code_block(
        doc,
        "// mobile/lib/utils/pressure_units.dart\n"
        "const double fullScaleKpa = 400.0;\n"
        "const double kpaPerIndex = 4.0; // 100 load index = 400 kPa\n"
        "\n"
        "double indexToKpa(double index) => (index * kpaPerIndex).clamp(0.0, fullScaleKpa * 1.5);\n"
        "double kpaToIndex(double kpa) => (kpa / kpaPerIndex).clamp(0.0, 150.0);\n"
        "String formatPressure(double index, {int decimals = 0}) => '${indexToKpa(index).toStringAsFixed(decimals)} kPa';"
    )
    
    add_paragraph_styled(
        doc,
        "The 400 kPa full-scale mapping was selected based on clinical plantar pressure literature for healthy adult "
        "in-shoe walking, where peak pressures typically reach 300 to 450 kPa under the heel and metatarsal heads. "
        "Five qualitative clinical pressure bands were defined:",
        bold_prefix="Clinical Pressure Bands: "
    )
    
    headers_bands = ["Pressure Range (kPa)", "Load Index", "Qualitative Band", "Color Indicator", "Clinical Significance"]
    data_bands = [
        ["0 – 99 kPa", "0.0 – 24.9", "Low", "Teal (#14B8A6)", "Light contact / swing phase / unloaded standing"],
        ["100 – 199 kPa", "25.0 – 49.9", "Mild", "Blue (#3B82F6)", "Normal midfoot support & gentle contact"],
        ["200 – 299 kPa", "50.0 – 74.9", "Moderate", "Amber (#F59E0B)", "Typical midstance bodyweight transfer"],
        ["300 – 359 kPa", "75.0 – 89.9", "High", "Orange (#F97316)", "Normal terminal stance push-off / heel strike peak"],
        ["360 – 400+ kPa", "90.0 – 100.0+", "Severe / Alert", "Rose / Red (#EF4444)", "Elevated peak pressure; potential ulceration risk in insensate foot"]
    ]
    add_styled_table(doc, headers_bands, data_bands, col_widths=[1.3, 1.0, 1.2, 1.4, 2.3])
    
    add_header_styled(doc, "Anatomical Foot Pressure Map Overhaul", level=2)
    add_paragraph_styled(
        doc,
        "The legacy FootPressureMap used a generic rounded rectangle with 8 uniform dots, which looked unconvincing. "
        "The widget was completely redesigned in mobile/lib/widgets/foot_pressure_map.dart to provide:",
        bold_prefix="Visual Redesign: "
    )
    add_bullet_styled(
        doc,
        "Accurate Podiatric Geometry: Renders an anatomical left-foot underside perspective with 5 distinct toes, "
        "a wide metatarsal forefoot, an inward medial arch contour, and a rounded heel.",
        bold_prefix="5-Toe Silhouette: "
    )
    add_bullet_styled(
        doc,
        "Underside Left-Foot Orientation: Looking at the bottom of the left foot, the medial side (big toe and medial heel) "
        "is correctly positioned on the right (x > 0.5), while the lateral side is on the left (x < 0.5).",
        bold_prefix="Anatomical Coordinates: "
    )
    add_bullet_styled(
        doc,
        "Smooth Multi-Stop Radial Heat-Map: Replaced hard solid circles with radial gradients clipped to the foot silhouette, "
        "visually mimicking commercial clinical pedobarography systems.",
        bold_prefix="Heat-Map Interpolation: "
    )
    add_bullet_styled(
        doc,
        "In-Situ kPa Value Labels: Each sensor zone displays its live calibrated kPa value inside the heat-map dot, "
        "providing immediate numerical clarity without needing to cross-reference tables.",
        bold_prefix="Direct Value Display: "
    )
    add_bullet_styled(
        doc,
        "5-Stop Pressure Legend: Accompanied by PressureLegend showing 0, 100, 200, 300, and 400+ kPa stops.",
        bold_prefix="Calibrated Legend: "
    )

def build_section_cadence_and_defect_fixes(doc):
    """Build Section 15: Cadence Bug Fix, UI Simplification & Lifecycle Corrections."""
    add_header_styled(doc, "Section 15: Cadence Bug Fix, UI Streamlining & Defect Corrections", level=1)
    
    add_header_styled(doc, "Bilateral Gait Cadence Bug Fix (Steps & Steps/Min)", level=2)
    add_paragraph_styled(
        doc,
        "During verification of simulated walking sessions, an anomaly in cadence reporting was identified: "
        "the app reported ~55 steps/min, whereas healthy adult human walking cadence is universally defined in "
        "biomechanics literature as 100 to 120 steps/min.",
        bold_prefix="Root Cause Identification: "
    )
    add_bullet_styled(
        doc,
        "Single-Insole vs. Bipedal Gait: A single insole only registers foot strikes for one foot (i.e., gait cycles / strides). "
        "Each stride represents two steps (left foot contact + right foot contact).",
        bold_prefix="Gait Mechanics: "
    )
    add_bullet_styled(
        doc,
        "Calculation Update: In AnalyticsService and GaitAnalysis, total steps is now calculated as contacts * 2, "
        "and cadence is calculated as (60000 / meanIntervalMs) * 2. With the simulated 1080 ms stride cycle, "
        "the cadence is now accurately reported as 111 steps/min (spm), perfectly matching clinical norms.",
        bold_prefix="Mathematical Fix: "
    )
    add_bullet_styled(
        doc,
        "Clear UI Labeling: All screens, charts, and exports clearly denote bilateral estimation: 'Demo Steps (both feet est.)' "
        "and 'Cadence (both feet est.)'.",
        bold_prefix="Transparent Labeling: "
    )
    
    add_header_styled(doc, "Session Summary Screen Simplification", level=2)
    add_paragraph_styled(
        doc,
        "User testing indicated that earlier revisions of the Session Summary screen presented too many raw engineering "
        "counters simultaneously, overwhelming the user. The screen layout was refactored into a clear 4-tier visual hierarchy:",
        bold_prefix="UX Refactoring: "
    )
    add_bullet_styled(
        doc,
        "Top 4 Headline Metric Cards (2x2 Grid): Peak Pressure (with qualitative band), Demo Steps (both feet), "
        "Estimated Cadence (spm), and Active Duration (mm:ss). Engineering counters ('Frames saved', 'Acquisition rate') "
        "were removed from the primary hero cards to prevent clutter.",
        bold_prefix="1. Hero Summary: "
    )
    add_bullet_styled(
        doc,
        "Anatomical Pressure Map with Interactive Toggle: Displays the 5-toe heat-map with live kPa values and 5-stop legend, "
        "with an instant SegmentedButton toggle to switch between Peak Pressure Heatmap and Stance Progression Trajectory (CoL).",
        bold_prefix="2. Plantar Visualizer: "
    )
    add_bullet_styled(
        doc,
        "Eight-Zone Distribution Card: Canonical 8-zone bar chart with color-ramp indicators matching the heat-map.",
        bold_prefix="3. Zone Breakdown: "
    )
    add_bullet_styled(
        doc,
        "Regional Peak Breakdown Card: Aggregates peak pressure by anatomical region (Rearfoot, Midfoot, Forefoot, Toes) in kPa.",
        bold_prefix="4. Regional Split: "
    )
    
    add_header_styled(doc, "Lifecycle & Network Defect Fixes", level=2)
    add_bullet_styled(
        doc,
        "SensorDataSource.isSimulated Interface Property: Added bool get isSimulated to the SensorDataSource interface "
        "and implemented it across all 5 data source classes. SessionController.stop() now dynamically checks "
        "_sensorSource.isSimulated instead of hardcoding true, preventing real BLE hardware sessions from being flagged as simulated.",
        bold_prefix="Sensor Source Flag: "
    )
    add_bullet_styled(
        doc,
        "ThemeController Lifecycle Memory Leak: In SmartSolApp.dispose() (mobile/lib/app.dart), added explicit disposal of "
        "_themeController when internally instantiated, preventing memory leaks on app re-instantiation.",
        bold_prefix="ThemeController Disposal: "
    )
    add_bullet_styled(
        doc,
        "Backend Host Binding Security: In backend/app/core/config.py, changed default host from 0.0.0.0 to 127.0.0.1, "
        "ensuring local development instances do not unintentionally expose endpoints to local area networks.",
        bold_prefix="Backend Network Binding: "
    )

def build_section_final_verification_scorecard(doc):
    """Build Section 16: System-Wide Synchronization, Wording Sweep & Final Acceptance Matrix."""
    add_header_styled(doc, "Section 16: Documentation Synchronization & Final Verification Matrix", level=1)
    
    add_header_styled(doc, "Backend, ML, Firmware & Documentation Synchronization", level=2)
    add_bullet_styled(
        doc,
        "Gemini AI Prompt: Updated backend/app/services/gemini_service.py system prompt to inform Gemini that 100 load index = 400 kPa, "
        "instructing it to always converse in kilopascals (kPa) and interpret cadence as both-feet estimation.",
        bold_prefix="Gemini Prompt: "
    )
    add_bullet_styled(
        doc,
        "Architecture Documentation: Synchronized docs/architecture.md, updating the anatomical coordinate table to exact values "
        "(heelMedial at 0.57, 0.82; heelLateral at 0.43, 0.82; etc.) and detailing the left-foot underside perspective.",
        bold_prefix="Architecture Spec: "
    )
    add_bullet_styled(
        doc,
        "Mobile-to-Backend Contract: Updated docs/backend-ml-contract.md explaining the dual-scale design.",
        bold_prefix="API Contract: "
    )
    add_bullet_styled(
        doc,
        "Firmware Documentation: Updated firmware/README.md with a dedicated section on future ADC-to-kPa physical calibration.",
        bold_prefix="Firmware Guide: "
    )
    add_bullet_styled(
        doc,
        "Accessibility Semantics Sweep: Updated Semantics label in FootPressureMap to 'Eight-zone plantar pressure map in kilopascals'.",
        bold_prefix="Semantics & A11y: "
    )
    
    add_header_styled(doc, "Comprehensive Verification Scorecard", level=2)
    add_paragraph_styled(
        doc,
        "Following completion of all items from the Claude handoff, the complete test suite and build pipelines were executed. "
        "Every single automated test and compilation target passed with zero errors and zero warnings:",
        bold_prefix="Test Execution Summary: "
    )
    
    headers_scorecard = ["Verification Domain", "Tool / Command Executed", "Scope & Tests Executed", "Result Status"]
    data_scorecard = [
        ["Flutter Static Analysis", "flutter analyze", "57 source and test files across mobile/", "0 issues (0 errors, 0 warnings)"],
        ["Flutter Automated Tests", "flutter test", "142 unit, widget, service, and integration tests", "142 / 142 PASSED (100%)"],
        ["FastAPI Backend Tests", "pytest backend/tests", "16 API, Gemini concurrency, & validation tests", "16 / 16 PASSED (100%)"],
        ["ML Pipeline Tests", "pytest ml/tests", "6 data parsing, training, & evaluation tests", "6 / 6 PASSED (100%)"],
        ["ESP32 Firmware Build", "pio run (esp32-s3-devkitc-1)", "C++ firmware compilation & linking", "SUCCESS (RAM 5.9%, Flash 8.3%)"],
        ["Android Debug APK Build", "flutter build apk --debug", "ARM64 release-ready debug package", "SUCCESS (app-debug.apk, 213.8 MB)"]
    ]
    add_styled_table(doc, headers_scorecard, data_scorecard, col_widths=[1.6, 2.0, 2.2, 1.4])
    
    add_callout_box(
        doc,
        "Acceptance Gate Passed",
        "FINAL SYSTEM READINESS: SmartSol is completely verified and production-ready for physical device testing. "
        "All user requirements — including calibrated pressure in kPa, anatomical foot map with 5 toes, simplified 4-metric session summary, "
        "bilateral cadence calculation (~111 spm), lifecycle leak fixes, and complete documentation synchronization — have been "
        "implemented and validated against the automated test suite with 100% passing results.",
        box_type="success"
    )
