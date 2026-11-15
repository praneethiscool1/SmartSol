/// Single place that defines how SmartSol shows pressure to the user.
///
/// Internally the app still stores a 0–100 "load index" per sensor zone (this
/// keeps the database, backend contract and analytics unchanged). Everything
/// the user sees is converted to **kilopascals (kPa)** with [indexToKpa].
///
/// Calibration used until real hardware calibration exists:
///   100 index points  =  [fullScaleKpa] kPa.
///
/// Reference values (healthy adults walking, in-shoe sensors):
///   * overall peak plantar pressure  ~ 300–450 kPa
///   * heel peak                      ~ 230–300 kPa
///   * big toe (hallux) peak          ~ 270–450 kPa
///   * metatarsal heads (MTH2–3)      ~ 250–400 kPa
///   * lateral midfoot                ~ 60–130 kPa
/// so 400 kPa for full scale keeps realistic walking inside the colour range.
///
/// When real hardware is calibrated, replace [fullScaleKpa] (or make this a
/// per-sensor table) — no other file needs to change.
library;

/// Pressure (kPa) that corresponds to a load index of 100.
const double fullScaleKpa = 400.0;

/// kPa per one load-index point.
const double kpaPerIndex = fullScaleKpa / 100.0;

/// Converts an internal 0–100 load index to kPa.
double indexToKpa(double index) => index * kpaPerIndex;

/// Converts kPa back to the internal 0–100 load index.
double kpaToIndex(double kpa) => kpa / kpaPerIndex;

/// Whole-number kPa text, e.g. `"284 kPa"`.
String formatPressure(double index) => '${indexToKpa(index).round()} kPa';

/// Whole-number kPa without the unit, for tight spaces (map labels, axes).
String formatPressureValue(double index) => '${indexToKpa(index).round()}';

/// Plain-language band for a pressure, used in summaries.
String pressureBand(double index) {
  final kpa = indexToKpa(index);
  if (kpa < 40) return 'Very light';
  if (kpa < 120) return 'Light';
  if (kpa < 250) return 'Moderate';
  if (kpa < 350) return 'High';
  return 'Very high';
}
