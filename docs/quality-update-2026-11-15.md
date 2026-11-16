# SmartSol quality and replay update — 15 November 2026

- All current load displays use the stored normalized 0–100 scale (idx). No arbitrary index-to-kPa conversion or population pressure range is used. SQLite values and API field names are unchanged.
- A selected session is compared only with recordings completed before it started. Five valid sessions are required, and each compared metric needs five contributing values. Pair comparisons use the reference preceding the older session. Trend bands explicitly describe the displayed collection retrospectively.
- A single unusual session does not establish persistent deviation. The existing v1 persistent-deviation field remains present and false until longitudinal evidence is implemented.
- The backend owns simulated-data provenance, overriding contradictory Gemini booleans. The prompt prohibits physical-unit conversion. This does not guarantee factual correctness of all generated prose.
- Replay includes a cycle explorer. Select a cycle and jump to its start, peak, or end. Navigation pauses at the nearest recorded timestamp, including irregularly spaced frames. Empty or internally inconsistent detections do not produce invented events.

Local recording, SQLite schema/history, offline operation, summary-only requests, separate cloud consent, simulator, firmware, and KiCad documentation are preserved. No SDK/model replacement, secret changes, or live cloud calls.

Cycle overlays, recording recovery, and calibrated real-hardware acquisition remain future work. This explorer links existing detections to recordings; it does not claim clinical gait-event validation.

## Verified results
- Flutter analysis: no issues.
- Flutter suite: 165 tests passed (final run).
- Backend and ML: 24 tests passed in 3.02 seconds using the project virtual environment.
- Android debug build: succeeded with `--target-platform android-arm64,android-arm`.
- Android SDK aapt and APK archive inspection both confirmed arm64-v8a and armeabi-v7a, including libflutter.so for each.
- APK: `D:\Storage\Codex\SmartSol\mobile\build\app\outputs\flutter-apk\app-debug.apk` (184,048,079 bytes).
- SHA256: D0866F5CF728BB5B19140D5A28D14A1BAAE230A965F3B23C1EE3DE7239B2BDE6.
- Build emitted Java native-access and Android SDK XML-version warnings; neither prevented the build.
- No phone installation or live Gemini request was performed in this update.

## Main implementation files
- Units: mobile/lib/utils/pressure_units.dart; related screens, charts, legend, export and insight wording.
- Baselines: mobile/lib/services/personal_baseline_service.dart; models/personal_baseline.dart; baseline_summary_card, session_comparison_screen and longitudinal_trend_chart.
- Replay: mobile/lib/widgets/cycle_explorer.dart (new); services/session_replay_controller.dart; screens/session_replay_screen.dart.
- Backend: backend/app/services/gemini_service.py and backend/tests/test_gemini_api.py.
- Regression coverage: mobile/test/cycle_explorer_test.dart (new), personal_baseline_service_test.dart, updated unit-display assertions and chronological fixtures.
- Documentation: README.md and this update. Dart formatting also normalized existing layout in other application/test files.
