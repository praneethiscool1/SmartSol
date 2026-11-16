# Pre-hardware software milestone

## Acceptance scope
1. Resilient recording: checkpoints, interrupted-recording recovery, safe save failure, lifecycle pause, frame validation.
2. Guided demonstrations and collection context, with clearly labelled synthetic scenarios and live quality guidance.
3. Gait exploration: timestamp-normalized cycle overlays with spread and rejected-cycle reasons; existing replay and comparison preserved.
4. Hardware preparation: parser for the current firmware CSV, buffering/ordering diagnostics, a local fault-injection workbench, and a documented future transport boundary. No fabricated BLE connection or calibration.
5. Data foundation: strict dataset validation, export-to-Python ingestion, reproducible CLI and tests; no simulated clinical training.
6. Presentation: coherent navigation, readiness/help screen, teacher walkthrough, acceptance checklist, verified ARM Android APK.

Physical board selection, electrical validation, BLE service negotiation, calibration, and real walking validation remain hardware-dependent gates. Cloud explanation is optional; offline demonstration must stand on its own.

## Implemented software phases (16 November 2026)
- Recording recovery: a separate transactional checkpoint database, incremental frame writes, recovery/discard UI, retained drafts after save failure, duplicate-recovery prevention, and background pausing.
- Guided recording: steady, slower-rhythm, forefoot-emphasis, packet-gap and saturated-channel synthetic scenarios; optional footwear/surface context. Synthetic scenarios are engineering exercises, not labelled diseases.
- Data integrity: source/sequence/timestamp/value checks before accepting frames; rejected data and recording gaps remain visible quality limitations. Saturated and interrupted sessions cannot establish a personal baseline.
- Gait explorer: per-cycle event navigation and time-normalized overlays for mean load or each zone, descriptive mean/spread after three usable cycles, and explicit exclusion reasons. CoL averaging now interpolates timestamps.
- Comparison: historical, completed, same-context references; per-metric five-session minimum. Trend bands describe the latest matching context. Cross-context direct comparisons have an explicit caution and no shared baseline.
- Hardware preparation: bounded, fragmented CSV decoder matching the existing firmware, uint32 rollover handling, sequence-loss counters, and a local packet-fault workbench. Hardware transport remains a clearly unavailable adapter until the protocol and board can be verified.
- ML foundation: strict identifiers/provenance/order validation; actual mobile JSON ingestion; reproducible local CLI producing validated frames, features and a validation report. No model trained.
- Presentation: guided setup, readable dark/light views, live quality guidance, in-app readiness/demo lab, version 1.1.0+2, and a teacher walkthrough with joint acceptance checklist.

## Preservation and migration
Completed history stays in smartsol.db. Schema v4 adds only context_json, defaulting old sessions to an empty context. Recovery uses smartsol_recovery.db. SQLite migration SQL is regression-tested against representative v3 data; actual Android upgrade behavior is on the joint phone checklist. No firmware, KiCad, API-key or configured-model edits were made. Backend summary fields remain unchanged; unknown regions and non-finite numbers are rejected.

## Automated verification
- Flutter full suite: 179 passed.
- Flutter analysis: no issues.
- Python backend/ML/SQLite-migration suite: 35 passed.
- Real Flutter JSON export → Python CLI: 85 frames validated, one simulated session, features generated; no training performed.
- Compact light/dark screens and large-text rendering exercised; previews rendered using Flutter widget tests, not a physical-device screenshot.
- APK build/architecture verification is recorded below after completion.

## Remaining acceptance boundary
Software implementation is complete for this scoped pre-hardware milestone. The joint Moto phone checklist remains: install over existing data, force-stop recovery, Android sharing, UI interaction and optional backend/cloud connectivity. No physical-sensor, BLE, calibrated-pressure, trained-model, live Gemini, or clinical-validation success is claimed.

## Main files added
- mobile/lib/services/recording_draft_store.dart
- mobile/lib/services/demo_sensor_data_source.dart
- mobile/lib/services/firmware_csv_decoder.dart
- mobile/lib/services/cycle_profile_service.dart
- mobile/lib/screens/recording_setup_screen.dart
- mobile/lib/screens/readiness_screen.dart
- mobile/lib/widgets/recovery_card.dart
- mobile/lib/widgets/cycle_overlay_card.dart
- mobile/test/pre_hardware_foundation_test.dart
- mobile/test/pre_hardware_visual_test.dart
- ml/src/smartsol_ml/import_export.py and __main__.py
- backend/tests/test_mobile_sqlite_migration.py
- docs/hardware-interface-and-validation.md
- docs/teacher-demo-and-final-checklist.md
- scripts/verify-pre-hardware.ps1

Existing acquisition/controller, analytics/models, SQLite storage, app navigation, comparison/replay/live screens, export, Python validators and regression tests were updated to connect these features. See the teacher guide for exact startup, install and local-ML commands.


## Verified Android artifact
- Debug APK built successfully on 16 November 2026 (Gradle assembleDebug, 73.3 seconds).
- Package com.smartsol.smartsol_mobile; version 1.1.0; versionCode 2.
- SDK aapt confirmed arm64-v8a and armeabi-v7a. ZIP inspection confirmed libflutter.so in both architecture folders.
- Output: D:\Storage\Codex\SmartSol\mobile\build\app\outputs\flutter-apk\app-debug.apk
- Size: 111,381,288 bytes.
- SHA256: 491a83b9b42e624403df45c753bfdacdbfe896cef03852a5c78e03ff5180610a.
- Non-fatal Java native-access and Android SDK XML-version warnings were emitted; build succeeded.
- Final readable widget-rendered previews: screenshots/milestone-final. Setup and gait overlay images were visually inspected; preview test passed.
- The APK has not been installed on the Moto phone in this milestone. Use the joint checklist before presenting it as device-accepted.
