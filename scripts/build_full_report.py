"""
SmartSol Full Handover & Development Word Report Generator.
"""

import os
import sys
import docx
from docx.shared import Inches, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.enum.table import WD_TABLE_ALIGNMENT
from docx.oxml import parse_xml
from docx.oxml.ns import nsdecls

from build_handover_report import (
    COLOR_PRIMARY, COLOR_SECONDARY, COLOR_ACCENT, COLOR_DARK_TEXT,
    COLOR_LIGHT_BG, COLOR_BORDER, COLOR_CALLOUT_BG_BLUE,
    COLOR_CALLOUT_BG_AMBER, COLOR_CALLOUT_BG_GREEN,
    set_cell_background, set_cell_margins, set_table_borders,
    add_header_styled, add_paragraph_styled, add_bullet_styled,
    add_callout_box, add_code_block, add_styled_table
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
    r_sub.font.color.rgb = RGBColor(13, 148, 136) # Teal
    
    p_desc = doc.add_paragraph()
    p_desc.paragraph_format.space_before = Pt(0)
    p_desc.paragraph_format.space_after = Pt(20)
    r_desc = p_desc.add_run("Complete Handover, Architectural Audit, Feature Implementation, and Verification Report\nFrom OpenAI Codex Handover to Phase 6E Completion & Full Codebase Optimization")
    r_desc.italic = True
    r_desc.font.size = Pt(11)
    r_desc.font.name = "Arial"
    r_desc.font.color.rgb = RGBColor(75, 85, 99)
    
    # Metadata Table
    headers = ["Metadata Field", "Specification & Details"]
    data = [
        ["Project Name", "SmartSol (Precision Plantar Load & Gait Monitoring System)"],
        ["Workstation Repository Root", "D:\\Storage\\Codex\\SmartSol"],
        ["Initial Handover Date", "November 4, 2026 (Codex Execution Terminated)"],
        ["Final Verification Date", "November 6–14, 2026 (Comprehensive Software Verification)"],
        ["Predecessor Engineering Agent", "OpenAI Codex (Terminated upon reaching platform usage limit)"],
        ["Successor Engineering Agent", "Antigravity AI (Advanced Agentic Coding, DeepMind Team)"],
        ["Target Mobile Environment", "Android 14+ (Motorola Moto G57 Power / ARM64-v8a verified)"],
        ["Frameworks & Toolchains", "Flutter 3.13.5+ (Dart 3.x), FastAPI 0.128+, SQLite Schema v3, PlatformIO (ESP32)"],
        ["Cloud AI Provider", "Google Gemini Developer API (gemini-3.6-flash via google-genai SDK)"],
        ["Current Git Baseline", "Commit 66e58f7 + 24 verified codebase improvements"],
        ["Verification Summary", "141/141 Flutter Tests Passed | 22/22 Pytest Passed | 0 Lints | APK Built"],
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

print("Part 1: Cover and Executive Summary builder ready.")
