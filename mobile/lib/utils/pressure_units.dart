/// Presentation of the simulated demo pressure.
///
/// Stored values stay as normalized 0-100 load indices (SQLite, backend wire
/// format, ML validators). For display, the demo convention is
/// `100 index points = 400 kPa` (`kPa = index * 4`). This is a declared
/// SIMULATION convention, NOT a physical calibration: real sensor readings
/// need per-zone calibration before any kPa value may be shown as measured.
///
/// Convert exactly once, at the display boundary. Never feed a kPa value back
/// into code that expects an index (use [kpaToIndex] for that).
library;

/// Demo full-scale value: an index of 100 is displayed as 400 kPa.
const double fullScaleKpa = 400.0;

/// kPa per index point of the demo convention.
const double kpaPerIndex = fullScaleKpa / 100.0;

/// Short provenance tag to attach to exported/derived demo values.
const String demoPressureScaleId = 'demo-scale-v1';

double indexToKpa(double index) => index * kpaPerIndex;

double kpaToIndex(double kpa) => kpa / kpaPerIndex;

/// Formats a stored session value without applying the demo scale to physical data.
String formatSessionPressure(double index, {required bool isSimulated}) =>
    isSimulated ? formatPressure(index) : '${index.round()}/100 load index';

/// "284 kPa" from an internal index.
String formatPressure(double index) => '${indexToKpa(index).round()} kPa';

/// "284" (no unit) from an internal index, for tight layouts that show the
/// unit elsewhere.
String formatPressureValue(double index) => '${indexToKpa(index).round()}';

/// Plain-language position on the demo scale. Descriptive only: this is not a
/// health classification and must not be presented as one.
String pressureBand(double index) {
  final kpa = indexToKpa(index);
  if (kpa < 40) return 'Very light';
  if (kpa < 120) return 'Light';
  if (kpa < 250) return 'Moderate';
  if (kpa < 350) return 'Firm';
  return 'Very firm';
}
