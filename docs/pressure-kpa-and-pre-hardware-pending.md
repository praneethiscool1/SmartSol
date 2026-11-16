# SmartSol: pressure in kPa and remaining pre-hardware work

Updated: 16 November 2026
Project: `D:\Storage\Codex\SmartSol`

## 1. The product requirement

SmartSol is intended to be understandable to patients. The primary pressure unit must be **kPa**, with simple walking summaries. Normalized indices, z-scores, sequence counters and other engineering details belong in an optional technical view.

The recent v1.1.0 software milestone incorrectly replaced patient-facing kPa displays with normalized indices (`idx`). That product decision must be corrected. Preserve its useful additions: recovery, guided scenarios, cycle exploration, quality checks, context-aware baselines and local Python ingestion.

The app currently uses simulated data. Show **“Demo — simulated pressure”** prominently and consistently. Do not represent demo values as measurements from a patient's foot.

## 2. Two different conversions: do not confuse them

### A. Simulated pressure, implementable now

The previous handover used a demo scale of **100 load-index points = 400 kPa**:

```text
simulated_pressure_kPa = normalized_demo_index * 4
normalized_demo_index = simulated_pressure_kPa / 4

Example: 70 index points -> 280 kPa of SIMULATED pressure.
```

This can restore the intended demonstration experience without rewriting existing SQLite recordings or the backend summary schema. It is a declared simulation/display convention, **not a physical calibration formula**. The 400 kPa endpoint is not a universal maximum or a healthy/dangerous threshold.

Recommended implementation:
1. Centralize the convention in a pressure-presentation service; name it explicitly as a demo conversion.
2. Return value, unit and provenance together, for example `value: 280`, `unit: kPa`, `source: simulated`, `calibration: demo-scale-v1`.
3. Apply it only to sessions explicitly marked simulated. Physical uncalibrated records must not silently use the demo multiplier.
4. Keep stored raw/index values unchanged. Convert once at the display/report boundary and prevent double conversion.
5. Apply the same conversion to numbers AND axes/legends in maps, charts, comparisons and overlays. For example an index-axis 0/25/50/75/100 becomes a demo-pressure axis 0/100/200/300/400 kPa.
6. Preserve the existing normalized summary API contract. Either send clearly labelled derived demo-pressure facts to the explanation layer, or perform a documented deterministic conversion there. Never let Gemini invent the conversion or change data provenance.
7. Export both provenance and units explicitly. If derived demo-kPa columns are added, keep the original load indices as separate fields; do not silently change the meaning of existing export columns.
8. Review older stored disclaimer text at presentation time so it does not contradict the new display. Do not rewrite historical recordings merely to change labels.

A more flexible future simulator can generate explicit per-zone kPa waveforms from documented scenarios. Do not mix those with the legacy index-times-four convention without a version tag.

### B. Real sensor pressure, hardware-dependent

**ADC counts cannot be converted to measured kPa using the demo multiplier.** Real conversion requires characterization of the fabricated sensor pads and the whole signal path.

The documented circuit uses a 3.3 V supply, Velostat sensor, 10 kOhm pull-down, multiplexer, buffer and ESP32-S3 ADC. Confirm the actual wiring before applying any divider equation.

For the documented arrangement (sensor above the output node, pull-down below):

```text
Vout = Vsupply * Rfixed / (Rsensor + Rfixed)
Rsensor = Rfixed * (Vsupply / Vout - 1)
```

This estimates resistance, not pressure. Supply variation, resistor tolerance, ADC response, buffering, settling and clipping affect it. A simplistic ADC/4095 * 3.3 calculation is not sufficient evidence of an accurate voltage measurement.

A physical pressure calculation can follow either path:

- **Direct calibration:** known applied pressure -> measured ADC/voltage/resistance -> fitted per-zone pressure function.
- **Force calibration:** known applied force -> fitted per-zone force function -> divide by a defined, justified loading area.

Unit conversion, when force and area are genuinely known:

```text
pressure_Pa = force_N / area_m2
pressure_kPa = force_N / area_m2 / 1000
pressure_kPa = 10 * force_N / area_cm2
```

For a controlled weight fixture, force is approximately mass_kg * 9.80665. This is for a calibration load applied to a known area; do not use a person's body weight divided by the entire insole area as their walking peak pressure. Contact area and force distribution change during walking.

Required calibration process once hardware exists:
1. Verify channel identity, unloaded noise, safe voltage range and stable acquisition.
2. Apply known loads over a defined area across the intended operating range, separately for each zone.
3. Record repeated loading and unloading measurements, including unloaded offsets, hysteresis, drift and saturation.
4. Fit a suitable per-zone monotonic mapping or lookup table. Do not assume a linear response merely because it is convenient.
5. Evaluate on measurements not used for fitting; document error, repeatability and the usable calibrated range.
6. Store a calibration ID/version, zone mapping, reference method, fit parameters, date and validity range.
7. Reject or visibly flag readings outside the valid range. Do not silently extrapolate or clip them into an apparently normal pressure reading.
8. Preserve raw ADC and calibration identity with real recordings so derived values are traceable.

The result from a small pad may be an average pressure over its characterized sensing area. It must not be described as a high-resolution local tissue peak without supporting measurement evidence.

## 3. Research values for realistic demonstrations

There is no single exact pressure for “human walking.” Do not create one global healthy cutoff from one paper. Foot region, speed, footwear, participant and device matter; barefoot platform measurements and in-shoe measurements are not interchangeable.

Examples verified in the published abstracts:

| Measurement context | Reported peak pressure |
|---|---:|
| Forefoot during walking in a study comparing cardiovascular exercises in healthy adults | 253 kPa |
| First toe after 10 minutes walking at 3 km/h, study of 12 healthy young people | 275.4 ± 168.7 kPa |
| First metatarsal head under the same condition | 369.4 ± 205.4 kPa |

Sources:
- Variations in plantar pressure variables across five cardiovascular exercises: https://pubmed.ncbi.nlm.nih.gov/17986910/
- Effects of Walking Speeds and Durations on Peak Plantar Pressures: https://pubmed.ncbi.nlm.nih.gov/36525323/

These examples can inform synthetic scenarios and explanatory documentation. They do not validate SmartSol sensors, establish patient-specific normality, or justify treatment advice. The ± values describe variability in the cited study, not SmartSol uncertainty.

Do not invent separate reference numbers for all eight zones from these few examples. Collect and document suitable regional evidence if a future feature genuinely needs those references.

## 4. Patient-facing corrections still required before presentation

### Highest priority: restore simple kPa presentation
- Restore explicitly simulated kPa on Home, Live, Summary, Replay, Comparison, trends, zone cards and charts.
- Keep one clear simulation label and a concise explanation; remove repeated technical warnings from the main experience without losing their substance.
- Use simple region names: heel, outer middle of foot, ball of foot and big toe. Keep exact sensor/anatomical names in technical details.
- Keep peak pressure distinct from an average over the entire recording, which includes unloaded portions. Do not relabel an average as a peak.
- Avoid a “high pressure” health classification derived solely from the arbitrary demo color scale.

### Simplify reports
Suggested main sections:
1. **Your walking summary** — duration, estimated steps and clearly labelled demo peak pressure.
2. **What we noticed** — plain descriptions linked to the relevant measurements.
3. **Compared with your earlier sessions** — only when an eligible same-context reference exists.
4. **Things to know** — simulation/calibration status and recording-specific quality limitations.
5. **Technical details** — optional indices, method, standard deviations, packet statistics and model status.

Keep the local rule engine and Gemini explanation separately identifiable. Gemini is an explanation service, not a trained SmartSol diagnosis model. Provenance must remain server-owned. Do not manufacture findings when measurements or baseline references are unavailable.

### Audit the new screens for the intended audience
The readiness screen, packet workbench, cycle statistics and detailed diagnostics are useful for the teacher/developer demonstration. Keep them available, but do not make patients navigate engineering tools for a normal recording or report. Consider a clearly named “Demo and technical tools” area rather than treating it as the main patient workflow.

## 5. Implementation locations to inspect

Paths below are relative to the project root:

- `mobile/lib/utils/pressure_units.dart`: centralized display conversion and formatting.
- `mobile/lib/utils/formatters.dart`: shared load formatting.
- `mobile/lib/widgets/pressure_legend.dart`, `session_chart.dart`, `foot_pressure_map.dart`: numeric/axis consistency.
- `mobile/lib/widgets/cycle_overlay_card.dart`, `longitudinal_trend_chart.dart`, `zone_distribution_card.dart`: derived displays and statistics.
- `mobile/lib/screens/home_screen.dart`, `live_session_screen.dart`, `session_summary_screen.dart`, `session_comparison_screen.dart`, `session_replay_screen.dart`: patient-facing labels.
- `mobile/lib/screens/ai_report_screen.dart`, `mobile/lib/utils/report_presentation.dart`, `mobile/lib/services/insight_service.dart`: simple report text and limitation grouping.
- `mobile/lib/services/session_backend_mapper.dart`: preserve normalized wire-field meanings and summary-only privacy.
- `backend/app/services/gemini_service.py`: currently prohibits index-to-kPa conversion; update coherently for explicitly simulated derived facts, not physical readings. Do not change model or SDK randomly.
- `mobile/lib/services/session_export_service.dart`: exports must declare original versus derived values and provenance.
- `mobile/test/`: adjust unit-display assertions and add provenance/axis regression coverage.

Existing handover references `HANDOFF_NEXT_CADENCE_AND_POLISH.md` and `HANDOFF_UI_REWORK.md` explicitly call for kPa. `HANDOFF_KPA_REWORK.md` is referenced by those notes but was not found in the inspected project. Both earlier DOCX reports were not available at their supplied paths during the latest check; do not claim to have reread them in full.

## 6. What is already implemented and must be preserved

- Offline-first eight-zone simulated recording and SQLite history.
- Guided synthetic scenarios, optional recording context and background pausing.
- Incremental recovery checkpoints, interrupted-recording recovery/discard, and save-failure recovery.
- Replay, cycle navigation, timestamp-normalized overlays and descriptive spread.
- Five-valid-prior-session requirement, per-metric eligibility and same-context filtering.
- Quality gates for invalid frames, packet gaps, saturation and interrupted sessions.
- Firmware CSV decoder and synthetic fault workbench.
- FastAPI summary analysis with separate backend/cloud consent.
- Local JSON export-to-Python validation and feature extraction; simulated training prohibition.

Last verified milestone before the requested kPa correction:
- Flutter analysis: no issues.
- Flutter tests: 179 passed.
- Python/backend/SQLite migration tests: 35 passed.
- Actual Flutter export -> Python CLI: 85 simulated frames validated.
- Android debug APK v1.1.0+2 built; arm64-v8a and armeabi-v7a verified.

These are historical results for the index-display build. They must be rerun after the kPa/report corrections. This document does not itself implement those corrections.

## 7. Remaining software acceptance work before hardware integration

1. Implement the patient-facing kPa and report corrections above.
2. Add tests proving: demo conversion occurs exactly once; raw/index fields remain unchanged; uncalibrated physical data never uses the demo scale; charts and text agree; no clinical classification is inferred from the display scale.
3. Verify the same session reads consistently across Home, Summary, Replay, Comparison, exports, local report and optional Gemini explanation.
4. Run Flutter analysis, all Flutter tests, backend/ML tests and the Android ARM debug build.
5. Install over the existing app on the Moto phone without uninstalling or clearing data.
6. Perform the joint phone checklist: old history retained, real Android database upgrade, recording/pause/resume, force-stop recovery, export/share, large text, offline behavior, consent and backend connection.
7. Check live Gemini only if that optional feature is to be demonstrated; mocked tests do not prove current model/key/quota access. Keep it optional so the teacher demonstration works offline.
8. Update the milestone report and teacher guide to describe kPa as simulated until physical calibration exists.

Supporting documents:
- `docs/teacher-demo-and-final-checklist.md`
- `docs/hardware-interface-and-validation.md`
- `docs/pre-hardware-milestone.md`

## 8. Work that genuinely requires hardware

- Electrical and mux-channel validation on the assembled board.
- Real serial capture and throughput/timestamp verification.
- Agreeing and validating BLE services, notification framing, reconnection and device identity. The current BLE adapter is intentionally unavailable; the CSV decoder is not a Bluetooth connection.
- Per-zone normalization and physical pressure calibration.
- Real walking reference measurements and validation of detected gait events.
- Collection of suitable consented real datasets before any clinical/custom gait model training.

**Completion rule:** call the software presentation-ready only after the kPa/report correction and phone acceptance pass. Call measured pressure available only after physical calibration is validated. Call hardware integration complete only after the actual board-to-phone path is tested.
