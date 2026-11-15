# HANDOFF — SmartSol UI/UX rework (written by Claude, UNTESTED — needs an agent that can run flutter)

## Design direction ("pressure lab")
Quiet instrument-style UI; the blue→red pressure scale is the ONLY saturated colour. Graphite/fog neutrals, hairline
borders instead of shadows, panel radius 20, control radius 14, heavy tightly-tracked numerals, sentence-case labels.
Brand: navy `#16324F` (light) / ice blue `#A9CBFF` (dark). Teal/mint "medical" palette was removed on purpose.
The memorable element is the dark **pressure-mat panel** (sensor-dot grid backdrop) that holds the foot map.

## Files changed (all in mobile/lib)
- `theme/app_theme.dart` — REWRITTEN: new palettes, `_build()` shared builder, text scale, nav bar (stadium indicator),
  buttons (min height 52), segmented buttons (stadium), inputs, snackbar, bottom sheet. New semantic fields `matBackground/
  matGrid/matText/matMutedText` (have defaults). Old token names (`primaryDeepTeal`, `accentMint`, ...) kept but VALUES changed.
  `AppTheme.matTheme` = cached dark theme used inside the mat panel. `AppTheme.panelRadius/controlRadius` added.
- `widgets/pressure_mat_panel.dart` — NEW. Dark panel + dot grid; wraps child in `Theme(data: AppTheme.matTheme)`.
- `screens/home_screen.dart` — REWRITTEN: hero is `_HeroMat` (live/last-session foot map + big peak kPa + legend + start button).
  Stat tile label 'Mean pressure' -> **'Typical peak'** (value = average of session peaks, kPa). Recent-session subtitle now
  `Peak NNN kPa` (falls back to mean if a stored session has no peak). All other strings unchanged.
- `screens/live_session_screen.dart` — map card -> `PressureMatPanel`; hairline bottom bar; icon colours.
- `screens/session_summary_screen.dart` — the heat-map/trajectory foot map is now wrapped in `PressureMatPanel`
  (+ import). Trajectory-mode overlay colours were designed for the light foot fill; check they still read on the dark mat.
- `widgets/sensor_reading_card.dart` — REWRITTEN: left pressure bar coloured with `pressureColor`, kPa value.

## FIRST: verify (nothing here has been compiled)
1. `flutter analyze` — expect possible issues: unused imports (`pressure_legend.dart` etc.), `const` lints, type errors.
2. `flutter test` — likely test updates needed: app_test / home tests that look for 'Mean pressure' (now 'Typical peak'),
   'Load 12.3' style subtitles, `Card` counts, theme_test (colours/radii), live_session_screen_test.
   Fix TESTS to match the new UI unless a test reveals a real bug (then fix the code).
3. Overflow check on 360x640 and 320x568 viewports (home hero row: text column + 154px-wide foot map; legend row).
4. Run on phone, screenshot Home (empty + after a session), Live, Summary in BOTH light and dark mode.

## NEXT (not done yet) — continue the same design language
- Session Summary, Replay, Comparison, History, Insights, AI Report, Settings: replace ad-hoc `Card(...)` + manual
  `BorderRadius.circular(14/16)` with theme radii (`AppTheme.panelRadius`), put the foot map / heat-map in
  `PressureMatPanel` (Summary heat-map card, Replay map, Comparison zone map), make big numbers `headlineSmall`
  / `displayMedium`, remove leftover all-caps labels (e.g. live screen `phase.name.toUpperCase()` -> sentence case
  AND update the test), keep every user-visible string that tests assert unless the test is updated too.
- Keep: kPa everywhere, offline-first, consent flow, 8-zone order, backend/.env untouched.
- Update this file and commit when done.
