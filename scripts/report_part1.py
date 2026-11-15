"""
Report Part 1: Cover, Executive Summary, Handover Audit, and Phase 6A (Gemini AI).
"""

import docx
from docx.shared import Inches, Pt, RGBColor
from build_handover_report import (
    COLOR_PRIMARY, COLOR_SECONDARY, COLOR_ACCENT, COLOR_DARK_TEXT,
    COLOR_LIGHT_BG, COLOR_BORDER, add_header_styled, add_paragraph_styled,
    add_bullet_styled, add_callout_box, add_code_block, add_styled_table
)

def build_cover_and_metadata(doc):
    """Build the title and metadata block."""
    p_title = doc.add_paragraph()
    p_title.paragraph_format.space_before = Pt(36)
    p_title.paragraph_format.space_after = Pt(6)
    r_title = p_title.add_run("SMARTSOL")
    r_title.bold = True
    r_title.font.size = Pt(28)
    r_title.font.name = "Arial"
    r_title.font.color.rgb = RGBColor(30, 58, 138)
    
    p_sub = doc.add_paragraph()
    p_sub.paragraph_format.space_before = Pt(0)
    p_sub.paragraph_format.space_after = Pt(4)
    r_sub = p_sub.add_run("Plantar Load & Gait Analytics Platform")
    r_sub.bold = True
    r_sub.font.size = Pt(15)
    r_sub.font.name = "Arial"
    r_sub.font.color.rgb = RGBColor(13, 148, 136)
    
    p_desc = doc.add_paragraph()
    p_desc.paragraph_format.space_before = Pt(0)
    p_desc.paragraph_format.space_after = Pt(20)
    r_desc = p_desc.add_run("Comprehensive Technical Handover, Architectural Audit, Feature Implementation, and Verification Report\nFrom OpenAI Codex Handover to Phase 6E Completion & Full Codebase Optimization")
    r_desc.italic = True
    r_desc.font.size = Pt(11)
    r_desc.font.name = "Arial"
    r_desc.font.color.rgb = RGBColor(75, 85, 99)
    
    headers = ["Metadata Field", "Specification & Details"]
    data = [
        ["Project Name", "SmartSol (Precision Plantar Load & Gait Monitoring System)"],
        ["Workstation Repository Root", "D:\\Storage\\Codex\\SmartSol"],
        ["Initial Handover Date", "November 4, 2026 (Codex Execution Terminated)"],
        ["Final Verification Date", "November 6–14, 2026 (Comprehensive Software Verification)"],
        ["Predecessor Engineering Agents", "OpenAI Codex (Initial base) & Claude 3.5 Sonnet (Biomechanical audit & UI spec)"],
        ["Primary Engineering Agent", "Antigravity AI (Advanced Agentic Coding, DeepMind Team)"],
        ["Target Mobile Environment", "Android 14+ (Motorola Moto G57 Power / Pixel 10a / ARM64-v8a verified)"],
        ["Frameworks & Toolchains", "Flutter 3.13.5+ (Dart 3.x), FastAPI 0.128+, SQLite Schema v3, PlatformIO (ESP32)"],
        ["Cloud AI Provider", "Google Gemini Developer API (gemini-3.6-flash via google-genai SDK)"],
        ["Current Git Baseline", "Commit 85404a6 (Clean main branch)"],
        ["Verification Summary", "158/158 Flutter Tests Passed | 22/22 Pytest Passed | 0 Lints | Clean APK | 6 Screenshots"],
    ]
    add_styled_table(doc, headers, data, col_widths=[2.2, 4.3])
    
    add_callout_box(
        doc,
        "Research Prototype & Medical Disclaimer",
        "SmartSol is an academic and engineering research prototype, NOT a certified medical device. "
        "The software platform does not provide clinical diagnoses, medical advice, or treatment plans. "
        "Plantar load values are normalized indices (0–100), not calibrated physical pressure in kPa. "
        "Centre-of-Load (CoL) paths and gait phase segmentations represent computational approximations "
        "derived from an 8-zone sensor array for exploratory and biomechanical monitoring purposes.",
        box_type="medical"
    )
    doc.add_page_break()

def build_executive_summary(doc):
    """Build Executive Summary & System Overview."""
    add_header_styled(doc, "Executive Summary & System Overview", level=1)
    
    add_paragraph_styled(
        doc,
        "SmartSol is an offline-first research and engineering platform designed to record, persist, "
        "analyze, visualize, and compare eight-zone plantar load distributions and temporal gait dynamics "
        "from an instrumented foot insole. The system bridges physical and simulated sensing with a dedicated "
        "50 Hz background acquisition engine, local SQLite database storage, deterministic biomechanical algorithms, "
        "longitudinal normative baseline tracking, interactive frame-by-frame session replay, dual-session comparison, "
        "standards-compliant CSV/JSON data export, and optional consent-gated Gemini cloud explanations.",
        bold_prefix="Platform Scope: "
    )
    
    add_paragraph_styled(
        doc,
        "On November 4, 2026, development of the SmartSol project was transferred to Antigravity AI after the "
        "previous engineering assistant (OpenAI Codex) exhausted its platform usage limit. At the point of handover, "
        "the project had several critical blockers: an incomplete and non-functional Gemini cloud AI integration, "
        "unhandled socket and HTTP 502 exceptions in the mobile client, missing Git version control at the project root, "
        "concurrency bottlenecks during high-frequency sensor acquisition, and a rudimentary mobile user interface. "
        "Antigravity AI took complete ownership of the repository, successfully established architectural baselines, "
        "and drove the project through six comprehensive engineering phases (Phase 6A through Phase 6E-3), deep-dive "
        "hardware diagnostics investigations, and a rigorous full-codebase audit.",
        bold_prefix="The Handover Context: "
    )
    
    add_header_styled(doc, "System Architecture & Subsystem Breakdown", level=2)
    
    add_paragraph_styled(
        doc,
        "The complete SmartSol technical ecosystem is organized into five tightly coupled, highly cohesive subsystems:"
    )
    
    add_bullet_styled(
        doc,
        "ESP32-S3 DevKitC-1 microcontroller driving a CD74HC4067 16-channel analog multiplexer with an MCP6001 "
        "rail-to-rail op-amp buffer. Acquires raw ADC counts across 8 Velostat/Linqstat piezoresistive zones at 50 Hz (20 ms interval). "
        "Provides USB serial framing, calibration baselines, and bench diagnostics.",
        bold_prefix="1. Firmware & Insole Sensing Layer (firmware/): "
    )
    add_bullet_styled(
        doc,
        "Offline-first Android application built with Flutter Material 3. Features a dedicated background Dart isolate "
        "for 50 Hz frame generation, UI notification throttling (33 ms, ~30 FPS), local SQLite persistence (Schema v3), "
        "interactive foot silhouette heatmaps, instantaneous Centre-of-Load tracking, historical session replay, "
        "session comparison, longitudinal trend tracking, and native export via Storage Access Framework (SAF).",
        bold_prefix="2. Mobile Application Client (mobile/): "
    )
    add_bullet_styled(
        doc,
        "Pure mathematical services executing on-device without cloud connectivity. CentreOfLoadService computes 2D spatial centroids "
        "in normalized foot space with swing-phase load thresholding (<5.0); GaitAnalysisService provides single-peak stance phase "
        "breakdowns (loading, stance, unloading); PersonalBaselineService establishes a 5-session normative reference profile with Z-scores.",
        bold_prefix="3. Biomechanical Analytics Engines: "
    )
    add_bullet_styled(
        doc,
        "Lightweight Python service built on FastAPI and Uvicorn. Exposes REST endpoints (/health, /api/v1/analyze-session, /api/v1/models/status, "
        "/api/v1/ai/explain-session). Employs a deterministic rule engine to evaluate asymmetry, load distribution, and stance quality without cloud dependencies.",
        bold_prefix="4. Local Backend Service (backend/): "
    )
    add_bullet_styled(
        doc,
        "Optional educational explanation service powered by Google Gemini (gemini-3.6-flash). Strictly consent-gated "
        "under a two-tier model (Local Backend Consent + Cloud Gemini Consent). Restricted strictly to simulated demonstration data; "
        "zero raw sensor frames or PII ever leave the mobile device.",
        bold_prefix="5. Cloud AI Layer (Google Gemini): "
    )
    
    add_header_styled(doc, "Master Milestone & Implementation Summary", level=2)
    
    milestone_headers = ["Phase", "Primary Commit", "Key Engineering Deliverables", "Outcome"]
    milestone_data = [
        ["Baseline", "12c0f38", "Initial handover audit, repo inspection, established pre-fix baseline", "Verified Clean"],
        ["Phase 6A", "39e5e7e\n5a9460f\n6616f0d", "Resolved Gemini timeout, structured schema formatting, 502/504 error mapping", "Live AI Explanation Working"],
        ["Phase 6B", "cd1209e\n9ba3096\n30c69ed", "50 Hz background Dart isolate, pipeline instrumentation (A-F), monotonic clock", "Zero Frame Drops (Moto G57)"],
        ["Phase 6C", "d033a28\n1ad8f88\nc55e321", "Material 3 UI/UX overhaul, SAF file export, CSV/JSON interval diagnostics", "100% Export Integrity"],
        ["Phase 6D-1", "b0b1052", "CentreOfLoadService, 2D centroid math, low-load filter, GaitPhaseBreakdown", "33 Unit Tests Passed"],
        ["Phase 6D-2", "8de5520", "ZoneDistributionCard, FootPressureMap CoL paths, GaitPhaseCard, BaselineCard", "100 Flutter Tests Passed"],
        ["Phase 6D-3", "e93a3b6", "SessionReplayController, 0.5x/1x/2x playback, scrubbable UI, mid-stance fix", "116 Flutter Tests Passed"],
        ["Phase 6D-4", "152665f", "Dedicated SessionComparisonScreen, LongitudinalTrendChart, HistoryScreen stats", "136 Flutter Tests Passed"],
        ["Phase 6E-1", "1058578", "Launcher name 'SmartSol', terminology alignment ('load' vs 'pressure'), comparison shortcut", "138 Flutter Tests Passed"],
        ["Phase 6E-2", "a0198bf", "Modernized README, architecture.md, setup.md, gemini-setup.md, backend contracts", "Docs 100% Synchronized"],
        ["Phase 6E-3", "a0198bf", "Final software verification, ARM64 ABI inspection, timeout audit, acceptance", "Accepted for Device Testing"],
        ["Diagnostics", "66e58f7", "Session 21 counter investigation, cross-isolate teardown lifecycle verification", "140 Flutter Tests Passed"],
        ["Full Audit", "Working Tree", "Subsystem audit: firmware GPIO guards, ML validators, backend mutex, SQLite close()", "141 Tests / 22 Pytest / Clean APK"],
    ]
    add_styled_table(doc, milestone_headers, milestone_data, col_widths=[0.9, 1.0, 3.4, 1.2])

def build_section_handover_and_phase_6a(doc):
    """Build Section 1 (Handover Audit) and Section 2 (Phase 6A Gemini Integration)."""
    add_header_styled(doc, "Section 1: The Initial Handover Event & Project Audit", level=1)
    
    add_paragraph_styled(
        doc,
        "When OpenAI Codex execution was abruptly halted due to usage limits on November 4, 2026, the user "
        "instructed Antigravity AI to perform a comprehensive, read-only inspection of the repository before making any code modifications. "
        "The objective was to establish the exact stopping point, identify root causes of existing errors, and outline an ordered plan.",
        bold_prefix="Handover Scenario: "
    )
    
    add_header_styled(doc, "Initial Repository Discovery & Baseline Creation", level=2)
    add_paragraph_styled(
        doc,
        "During the initial inspection, Antigravity AI discovered that the repository root was not yet initialized as a Git repository. "
        "To establish reproducible provenance and ensure that zero historical work was accidentally lost, Antigravity AI initialized "
        "Git at the workspace root, verified file exclusions in .gitignore (ensuring .env and build directories remained untracked), "
        "and committed the safe pre-fix baseline:"
    )
    add_code_block(
        doc,
        "commit 12c0f384b5f9418d967048d8be86c77b2d385af8\n"
        "Author: praneethiscool1 <praneethiscool1@gmail.com>\n"
        "Date:   2026-11-04 16:37:46\n"
        "        chore: establish safe pre-fix baseline commit"
    )
    
    add_header_styled(doc, "Exact Codex Stopping Point & Root Cause Diagnosis", level=2)
    add_paragraph_styled(
        doc,
        "Inspection of the active files revealed that Codex had been attempting to wire up the Gemini AI explanation feature. "
        "Specifically, the user had reported that requesting an AI explanation failed on their Android phone with a generic "
        "'Backend offline' or timeout error. Codex had attempted several ad-hoc edits across backend/app/services/gemini_service.py "
        "and mobile/lib/screens/ai_report_screen.dart, but was halted before achieving a working integration. "
        "Antigravity AI diagnosed the three root causes:"
    )
    
    add_bullet_styled(
        doc,
        "Thinking Model Latency & Token Exhaustion: The backend was configured to use gemini-3.6-flash. "
        "Because gemini-3.6-flash is a reasoning model, by default it utilized extensive internal 'thinking' tokens before "
        "emitting its final JSON response. With max_output_tokens set to a low value or default thinking levels, the model "
        "routinely spent 45 to 60+ seconds reasoning, causing HTTP request timeouts.",
        bold_prefix="1. Root Cause 1 (Thinking Model Latency): "
    )
    add_bullet_styled(
        doc,
        "Pydantic Response Schema Keyword Incompatibility: The google-genai SDK's response_schema parameter "
        "was being passed a Pydantic model containing schema keywords (e.g. title, definitions) that the Google Gemini API "
        "rejected or caused the model to wrap output in markdown code blocks (```json ... ```) rather than raw JSON.",
        bold_prefix="2. Root Cause 2 (Structured Schema Incompatibility): "
    )
    add_bullet_styled(
        doc,
        "Mobile Client Error Classification & Timeout Mismatch: In backend_client.dart, the HTTP client timeout "
        "was set shorter than or equal to the backend upstream timeout. When the backend took 45s to query Gemini, the Flutter client "
        "socket severed prematurely. Furthermore, any HTTP 502 (Bad Gateway) or 504 (Gateway Timeout) returned by FastAPI was "
        "swallowed and displayed to the user as 'Backend connection failed' rather than an upstream AI service timeout.",
        bold_prefix="3. Root Cause 3 (Client Error Misclassification): "
    )
    
    add_header_styled(doc, "Section 2: Phase 6A — Gemini AI Integration & Error Coordination", level=1)
    
    add_paragraph_styled(
        doc,
        "To resolve the Codex blockers without altering core architecture, Antigravity AI implemented a synchronized, "
        "three-stage fix across the Python backend and Flutter mobile client:"
    )
    
    add_header_styled(doc, "Backend Fixes: Structured Output, Thinking Control & Timeouts", level=2)
    add_paragraph_styled(
        doc,
        "In backend/app/services/gemini_service.py and backend/app/api/routes.py:",
        bold_prefix="Implementation: "
    )
    add_bullet_styled(
        doc,
        "Configured reasoning parameters via GenerateContentConfig: set thinking_config={'thinking_level': 'low'} "
        "and max_output_tokens=2048. This instructed gemini-3.6-flash to produce concise reasoning and immediately emit structured JSON.",
        bold_prefix="Reasoning Parameter Tuning: "
    )
    add_bullet_styled(
        doc,
        "Implemented defensive markdown fence stripping in _clean_json_markdown() to ensure that even if the model "
        "returned JSON wrapped in ```json ... ``` blocks, it was cleanly extracted and parsed.",
        bold_prefix="Defensive JSON Extraction: "
    )
    add_bullet_styled(
        doc,
        "Introduced granular exception hierarchy: GeminiUnavailableError (HTTP 403), GeminiProviderError (HTTP 502), "
        "and GeminiRateLimitError (HTTP 429), returning explicit HTTP status codes to the mobile client.",
        bold_prefix="Exception Classification: "
    )
    add_bullet_styled(
        doc,
        "Synchronized upstream timeouts: GEMINI_REQUEST_TIMEOUT_SECONDS was set to 60 seconds.",
        bold_prefix="Timeout Synchronization: "
    )
    
    add_header_styled(doc, "Mobile Fixes: Timeout Coordination & Error Presentation", level=2)
    add_paragraph_styled(
        doc,
        "In mobile/lib/services/backend_client.dart, backend_config.dart, and screens/ai_report_screen.dart:",
        bold_prefix="Implementation: "
    )
    add_bullet_styled(
        doc,
        "Increased client timeout to 75 seconds (aiTimeout = const Duration(seconds: 75)), guaranteeing that the Flutter client "
        "never severs the connection while the backend is waiting on the 60-second upstream Gemini call.",
        bold_prefix="Client Socket Lifetime: "
    )
    add_bullet_styled(
        doc,
        "Updated error handling in ai_report_screen.dart to distinguish between local backend disconnections (port forwarding issues) "
        "and upstream Gemini provider failures (HTTP 502/504), giving clear user feedback.",
        bold_prefix="UI Error Discrimination: "
    )
    add_bullet_styled(
        doc,
        "Preserved offline sovereignty: If Gemini is unavailable, consent is declined, or quota is exceeded, the app cleanly displays "
        "the local rule-engine insights without crashing or blocking the user.",
        bold_prefix="Offline Fallback: "
    )
    
    add_callout_box(
        doc,
        "First Real Gemini Explanation Milestone Achieved",
        "Following these changes (Commits 39e5e7e, 5a9460f, and 6616f0d), the user successfully generated and displayed "
        "the first real Gemini-powered walking session explanation on their Android phone (Motorola Moto G57 Power) "
        "via USB reverse port forwarding (adb reverse tcp:8000 tcp:8000). The response accurately explained 8-zone loading, "
        "cadence, and stance symmetry while strictly maintaining non-clinical medical disclaimers.",
        box_type="success"
    )

print("Part 1: Functions for Cover, Exec Summary, Section 1 and Section 2 ready.")
