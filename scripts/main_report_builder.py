"""
Main Driver Script for Building the SmartSol Full Handover Word Report.
"""

import os
import shutil
import docx
from docx.shared import Inches

from report_part1 import build_cover_and_metadata, build_executive_summary, build_section_handover_and_phase_6a
from report_part2 import build_section_phase_6b_and_6c, build_section_phase_6d1, build_section_phase_6d2_and_6d3
from report_part3 import build_section_phase_6d4, build_section_phase_6e, build_section_session_21_investigation
from report_part4 import build_section_codebase_audit, build_section_git_provenance, build_section_verification_and_roadmap
from report_part5 import build_section_kpa_rework_and_anatomical_map, build_section_cadence_and_defect_fixes, build_section_final_verification_scorecard
from report_part6 import (
    build_section_claude_audit_and_regional_peak,
    build_section_gemini_peak_payload,
    build_section_pressure_lab_ui,
    build_section_compact_screens_and_visual_verification
)

def main():
    print("Initializing Word Document (.docx)...")
    doc = docx.Document()
    
    # Configure 0.75-inch margins for professional presentation
    sections = doc.sections
    for section in sections:
        section.top_margin = Inches(0.75)
        section.bottom_margin = Inches(0.75)
        section.left_margin = Inches(0.75)
        section.right_margin = Inches(0.75)
        
    print("Building Cover Page and Metadata Block...")
    build_cover_and_metadata(doc)
    
    print("Building Executive Summary & Architecture Breakdown...")
    build_executive_summary(doc)
    
    print("Building Section 1 & 2: Handover Audit and Phase 6A (Gemini AI)...")
    build_section_handover_and_phase_6a(doc)
    
    print("Building Section 3: Phase 6B & 6C (Acquisition Isolate & UI/UX)...")
    build_section_phase_6b_and_6c(doc)
    
    print("Building Section 4: Phase 6D-1 (Centre-of-Load Mathematical Engine)...")
    build_section_phase_6d1(doc)
    
    print("Building Section 5 & 6: Phase 6D-2 & 6D-3 (Visualizations & Session Replay)...")
    build_section_phase_6d2_and_6d3(doc)
    
    print("Building Section 7: Phase 6D-4 (Session Comparison & Trends)...")
    build_section_phase_6d4(doc)
    
    print("Building Section 8: Phase 6E (Audit, UI Polish, Docs, Acceptance)...")
    build_section_phase_6e(doc)
    
    print("Building Section 9: Deep-Dive Investigation (Session 21 Pipeline Counters)...")
    build_section_session_21_investigation(doc)
    
    print("Building Section 10: Full Codebase Audit & Improvement Pass...")
    build_section_codebase_audit(doc)
    
    print("Building Section 11: Complete Git Commit History & Provenance...")
    build_section_git_provenance(doc)
    
    print("Building Section 12 & 13: Initial Verification Matrix & Phase 7 Roadmap...")
    build_section_verification_and_roadmap(doc)
    
    print("Building Section 14: Phase 6F (Plantar Pressure kPa Calibration & Anatomical Foot Map)...")
    build_section_kpa_rework_and_anatomical_map(doc)
    
    print("Building Section 15: Cadence Bug Fix, UI Streamlining & Defect Corrections...")
    build_section_cadence_and_defect_fixes(doc)
    
    print("Building Section 16: Documentation Synchronization & Final Acceptance Matrix...")
    build_section_final_verification_scorecard(doc)
    
    print("Building Section 17: Claude's Biomechanical Audit & Regional Peak Refactoring...")
    build_section_claude_audit_and_regional_peak(doc)
    
    print("Building Section 18: Section 3c Backend Gemini Peak Payload Contract...")
    build_section_gemini_peak_payload(doc)
    
    print("Building Section 19: 'Pressure Lab' Instrument-Grade UI/UX Overhaul...")
    build_section_pressure_lab_ui(doc)
    
    print("Building Section 20: Compact Viewport Hardening, Visual Audit & Final Acceptance...")
    build_section_compact_screens_and_visual_verification(doc)
    
    output_filename = "SmartSol_Full_Handover_and_Development_Report.docx"
    output_path = os.path.abspath(output_filename)
    
    print(f"Saving Word document to {output_path}...")
    doc.save(output_path)
    
    file_size_kb = os.path.getsize(output_path) / 1024
    print(f"Document successfully created! File size: {file_size_kb:.1f} KB")
    
    # Also copy to Artifact directory for persistent artifact accessibility
    artifact_dir = r"C:\Users\prane\.gemini\antigravity\brain\b51fc2e7-fbee-4718-833b-95e67bd304ce"
    if os.path.exists(artifact_dir):
        artifact_path = os.path.join(artifact_dir, output_filename)
        shutil.copyfile(output_path, artifact_path)
        print(f"Copied report to artifact directory: {artifact_path}")

if __name__ == "__main__":
    main()
