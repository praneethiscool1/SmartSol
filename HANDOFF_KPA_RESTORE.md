# HANDOFF — restore simulated kPa display (written by Claude, UNTESTED)

Context: the v1.1.0 milestone had replaced patient-facing kPa with normalized "idx". Product requirement
(see `pressure-kpa-and-pre-hardware-pending.md`): show **simulated demo kPa** (`kPa = index * 4`, 100 index = 400 kPa,
id `demo-scale-v1`). Stored data (SQLite, backend wire format, ML validators, export columns) stays in 0-100 indices;
conversion happens ONCE at the display boundary. It is a declared simulation convention, not a calibration.

## Source edits made (all untested)
mobile/lib:
- `utils/pressure_units.dart` REWRITTEN: `fullScaleKpa`, `kpaPerIndex`, `demoPressureScaleId`, `indexToKpa`, `kpaToIndex`,
  `formatPressure` -> "284 kPa", `formatPressureValue`, `pressureBand` (Very light/Light/Moderate/Firm/Very firm — deliberately
  NOT "high/very high": no health classification from the colour scale).
- `utils/formatters.dart`: comment only (formatLoad -> formatPressure).
- `widgets/pressure_legend.dart`: "Pressure (kPa, demo scale)", labels 0/100/200/300/400.
- `widgets/session_chart.dart`: y labels 400/300/200/100/0 (plot still index/100).
- `widgets/zone_distribution_card.dart`: footnote 'Peak pressure per zone in kPa. Simulated demo values are approximate, not calibrated measurements.'
- `widgets/longitudinal_trend_chart.dart`: meanLoad metric label 'Mean Pressure', unit 'kPa', values + baseline mean/SD via
  `_scale()` which converts ONLY the meanLoad metric (cadence/stance untouched); new disclaimer text; imports pressure_units.
- `screens/session_comparison_screen.dart`: 'Mean pressure' row in kPa; eight-zone card now uses `maximumByZone` with kPa diffs
  (percent computed from index values); regional card in kPa; disclaimer reworded.
- `screens/session_summary_screen.dart`, `home_screen.dart` (Typical peak unit 'kPa'), `insights_screen.dart`,
  `ai_report_screen.dart`, `settings_screen.dart`, `widgets/sensor_reading_card.dart`: wording idx -> kPa.
- `screens/session_replay_screen.dart` + `test/session_replay_test.dart`: see HANDOFF_UI_REWORK.md "BATCH 2".
- `services/insight_service.dart`: consolidatedDisclaimer reworded to kPa; generic-disclaimer detection also matches 'kPa'.
- `services/session_export_service.dart`: disclaimer/CSV calibration header explain demo scale; JSON `export_metadata.demo_display_scale`
  added. Export VALUES and `units: normalized_load_index` are unchanged on purpose.
backend:
- `app/services/gemini_service.py`: payload gains `demo_pressure_scale`, `zone_peak_demo_kpa`, `zone_average_demo_kpa`
  (index*4, deterministic, server-computed); prompt now tells Gemini to use ONLY those kPa fields, label them simulated demo kPa,
  keep peak vs average distinct, never call values high/low/safe, and no longer forbids kPa. Also fixed mojibake "100-120 spm".

## YOU MUST DO NEXT
1. `flutter analyze`; fix errors (e.g. missing imports of `pressure_units.dart`, unused variables).
2. `flutter test`: update every assertion that still expects "idx", "Load index (0-100)", old disclaimers, legend labels
   0/25/50/75/100, `pressureBand` strings, 'Mean load' comparison label (now 'Mean pressure'), trend 'Mean Load' label
   (now 'Mean Pressure'), export disclaimer strings, insight_service disclaimer. Do NOT weaken tests — update expected strings/values
   (e.g. index 70 -> '280 kPa').
3. `pytest backend/tests ml/tests` — update Gemini prompt/payload tests (no longer asserts "Never convert indices to kPa");
   verify the Python ingestion CLI still accepts the exported JSON (new `demo_display_scale` key) — if its schema is strict, allow the key.
4. ADD regression tests: (a) `indexToKpa(70)==280`, `kpaToIndex` round trip; (b) stored `SensorFrame.loads`/export values are NOT multiplied
   (export `units` still `normalized_load_index`, values unchanged); (c) legend + SessionChart axis end at 400; (d) trend chart cadence metric is not scaled;
   (e) Gemini payload `zone_peak_demo_kpa == 4 * maximum_load_index`.
5. Also check for any other "idx" / "normalized load" text in tests, docs (`docs/teacher-demo-and-final-checklist.md`,
   `docs/pre-hardware-milestone.md`, README, architecture.md, backend-ml-contract.md) and update them to describe kPa as SIMULATED until calibration.
6. Overflow checks 360x640 / 320x568 light+dark, screenshots, `flutter build apk --debug`, commit. Then mark verified here.

## Still open (from the pending-work document)
- "Demo — simulated pressure" label should be prominent/consistent (DemoBanner currently says 'DEMO / SIMULATED DATA').
- Simple region names (heel / outer middle of foot / ball of foot / big toe) in the main UI; exact names only in technical details.
- Report restructure (summary / what we noticed / compared with earlier / things to know / technical details) and moving readiness,
  packet workbench, cycle stats into a "Demo and technical tools" area. Not started.
- Phone acceptance checklist (doc section 7) requires the user's Moto phone.
