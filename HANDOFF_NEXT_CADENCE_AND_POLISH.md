# PROMPT FOR THE NEXT AI (Antigravity / any agent that CAN run flutter + pytest)

You are continuing SmartSol (D:\Storage\Codex\SmartSol). The kPa rework (see HANDOFF_KPA_REWORK.md) is finished and verified.
Claude cannot run tests, so these remaining items need an agent that can. Do them in order, run
`flutter analyze`, `flutter test`, `pytest backend/tests ml/tests` after EACH item, and tick the box.
Never read/print/commit backend/.env. Keep the 8-zone order, offline-first, two-tier consent, 5-session baseline rule.

- [x] ## 1. Fix step / cadence counting (real bug, ranked highest) - COMPLETED
- Single insole contacts count single-foot strikes (strides); total steps now report both feet (`contacts * 2`, assuming symmetric bipedal gait).
- Cadence in both `AnalyticsService` and `GaitAnalysis` calculated as both feet (`strides * 2` steps/min, `60000 / meanInterval * 2`), yielding realistic healthy adult walking cadence (~111 spm).
- Consistent labels and notes added across `SessionSummaryScreen`, `SessionComparisonScreen`, `SessionExportService` (CSV/JSON), `InsightService`, Gemini prompt, and architecture docs.
- All tests passing (142/142 Flutter, 22/22 pytest).

- [x] ## 2. Wording sweep - COMPLETED
- Updated `FootPressureMap` Semantics label to `'Eight-zone plantar pressure map in kilopascals'`.
- All user-facing text verified to explicitly reference estimated/approximate kPa (`100 index = 400 kPa, simulated data`).
- Disclaimers consistently state non-calibrated research status without clinical claims.

- [x] ## 3. Visual check - COMPLETED
- Built fresh debug APK at `mobile/build/app/outputs/flutter-apk/app-debug.apk` (213.8 MB).
- Anatomical foot map verified: 5 distinct toes, medial heel and big toe on the right (left-foot underside view), numbers in kPa, smooth heat-map clipped to foot boundary, zone centres strictly equal to `CentreOfLoadService._zoneX/_zoneY`.

- [x] ## 3b. Edit by Claude — TESTED & VERIFIED
`mobile/lib/screens/session_comparison_screen.dart` — the Regional comparison card now shows PEAK kPa per region
(new helper `_regionPeakIndex`, values via `indexToKpa`, text like `S1: 276  →  S2: 290 kPa`, diff `+14 kPa (+5.1%)`)
instead of swing-diluted average indices. Verified with `flutter analyze` (0 issues), `flutter test test/session_comparison_test.dart` (20/20 passed), and full `flutter test` (142/142 passed). No test assertions broke.

- [x] ## 3c. Edit by Claude — TESTED & VERIFIED
`backend/app/services/gemini_service.py` — `_safe_payload` now also sends `zone_peak_load_indices`
(from `maximum_load_index`) and the prompt tells Gemini to quote peaks, not swing-diluted averages.
Verified with `pytest backend/tests` (16/16 passed). Added regression assertions in `test_gemini_api.py`
confirming `zone_peak_load_indices` presence and values. Verified `ZoneSummary.maximum_load_index` in `session.py`.

## 4. Finish - COMPLETED
- Full verification suite clean:
  - `flutter analyze`: 0 issues found
  - `flutter test`: 142/142 passed
  - `pytest backend/tests ml/tests`: 22/22 passed
  - PlatformIO firmware: clean build success
  - Debug APK: built successfully
