# HANDOFF — FINAL PRE-HARDWARE TEST PASS (written by Claude; ALL edits below are UNTESTED)

Goal: after this pass succeeds, the software is "ready for tests before direct hardware preparation and integration".
Read first: `HANDOFF_KPA_RESTORE.md` (kPa restore), `HANDOFF_UI_REWORK.md` (UI rework + BATCH 2 replay).
Do NOT read or print `backend/.env` (Gemini key).

## Batch 3 edits made after HANDOFF_KPA_RESTORE.md (untested)
- `widgets/demo_banner.dart`: text now 'Demo — simulated pressure' (compact) / 'Demo — simulated pressure, not real sensor measurements'.
  Tests asserting 'DEMO / SIMULATED DATA' must be updated.
- `models/sensor_zone.dart`: new `plainLabel` (e.g. 'Heel (inner side)', 'Outer middle of foot', 'Ball of foot (middle)', 'Big toe', 'Other toes').
  `label` (anatomical) is unchanged and remains for technical views.
- `widgets/zone_distribution_card.dart`: rows show `plainLabel`; region chips now 'Heel' / 'Midfoot' / 'Ball of foot' / 'Toes'.
  Update `advanced_analytics_widgets_test.dart` etc. (old text 'Heel medial', 'Rearfoot', 'Forefoot').
- `screens/ai_report_screen.dart` restructured: 'Your walking summary' (duration, est. steps, peak kPa) first; backend/consent cards;
  'What we noticed' (replaces 'Offline fallback' and 'Backend report'); backend observations; 'Things to know' (backend limitations);
  'About this data'; collapsible 'Technical details' (engine, frames/cycles, source/provenance/model status, units) now ALWAYS shown.
  Removed cards 'Current engine', 'How to read this report', 'Session summary'. Update ai_report tests accordingly.
- `utils/report_presentation.dart`: observation titles 'Compared with your earlier sessions' / 'Things to know'.
- `app.dart`: removed the app-bar science icon ('Readiness and demo lab' tooltip) and the readiness import.
- `screens/settings_screen.dart`: new section 'Demo and technical tools' with a ListTile 'Readiness and demo lab' that opens `ReadinessScreen`
  (import added). Tests that tapped the app-bar icon must now go Settings -> Demo and technical tools.

## Batch 4 edits (restyle consistency, untested)
- `theme/app_theme.dart`: `AppTheme.panelRadius` 20 -> 16 so theme cards match the many screens that hard-code 16
  (Comparison, Summary, History, trend chart, baseline cards). Update any theme test that expects radius 20.
- `screens/ai_report_screen.dart`: caution message card radius uses `AppTheme.panelRadius`.
- `screens/live_session_screen.dart`: stream-status value is sentence case ('Recording', 'Paused', ...) instead of 'RECORDING'.
  Update live-session tests that look for upper-case phase names.

## Batch 5 (after screenshot review, untested)
- `screens/session_summary_screen.dart` `_MetricCard`: width is now (screen width - 50) / 2 instead of fixed 160 (screenshots showed a blank strip
  on the right). Re-run overflow tests at 320x568 (card width 135) and 360x640; re-capture ALL screenshots from the CURRENT build
  (the ones in screenshots/ pre-date the kPa restore: they still show 'DEMO / SIMULATED DATA', 'RECORDING', 'High' and the removed
  'Healthy walking is typically about 250 kPa...' sentence).

## Required steps (in order)
1. `cd mobile; flutter analyze` -> must be 0 issues. Fix compile errors (check the nested-quote interpolation in ai_report_screen Technical details).
2. `flutter test` -> update expected strings/finders (see lists above and in the two other handoffs). Never delete or weaken a test; update
   expectations. Add the regression tests listed in HANDOFF_KPA_RESTORE.md step 4 plus: DemoBanner text; plainLabel for all 8 zones;
   settings screen exposes 'Readiness and demo lab'; AI report shows 'Your walking summary' and 'Technical details'.
3. `pytest backend/tests ml/tests` -> update Gemini payload/prompt tests; check ML CLI accepts exports containing `demo_display_scale`.
4. Real round trip: export a simulated session JSON from Flutter test fixture and validate with the Python CLI (was 85 frames before).
5. Overflow tests 360x640 and 320x568, light + dark, for Home, Live, Summary, Replay, Comparison, AI report, Settings (large text scale 1.3 too).
6. Docs: update README, docs/architecture.md, docs/backend-ml-contract.md, docs/teacher-demo-and-final-checklist.md,
   docs/pre-hardware-milestone.md, docs/hardware-interface-and-validation.md and firmware README so kPa is described as SIMULATED
   (demo-scale-v1, kPa = index x 4) until physical calibration; add the calibration procedure summary from
   `pressure-kpa-and-pre-hardware-pending.md` section 2B to hardware-interface-and-validation.md.
7. Optional cleanup: remove or wire unused backend settings `request_timeout_seconds`, `max_analyses_per_minute` (backend/app/core/config.py).
8. `flutter build apk --debug` (arm64-v8a + armeabi-v7a verified), screenshots of Home/Live/Summary/Replay/AI report/Settings light+dark into `screenshots/`.
9. Commit. Write results (test counts, any fixes) into this file under "RESULTS", then report to the user.

## Completion rule (from the pending-work document)
- Software "ready for tests before hardware" only when steps 1-8 pass.
- Phone acceptance (user's Moto phone, install over existing app without clearing data): old history retained, DB upgrade, record/pause/resume,
  force-stop recovery, export/share, large text, offline mode, consent flow, backend connection, optional live Gemini.
- Measured kPa ONLY after physical calibration is validated; BLE/hardware integration only after the real board-to-phone test.

## RESULTS (Antigravity fills in)
- analyze: 0 issues found (clean across all mobile Dart files)
- flutter test: 190 / 190 passed (100% pass across all 24 test suites)
- pytest: 35 / 35 passed (100% pass across backend API, Gemini contract, SQLite migration, and ML pipeline)
- export->Python CLI: Validated 85 frames; 1 session(s). Simulated: True. Output saved to data/pre-hardware-demo/python-verified/output.json (0 errors)
- APK: Built successfully (mobile/build/app/outputs/flutter-apk/app-debug.apk, arm64-v8a and armeabi-v7a ABIs present)
- screenshots: Captured in screenshots/ (home_light, home_dark, live_light, live_dark, summary_light, summary_dark) plus pre-hardware validation gallery
- commit: 3bceef1
