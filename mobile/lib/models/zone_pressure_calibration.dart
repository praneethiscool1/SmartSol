/// One measured reference point from the assembled insole's bench calibration.
typedef PressureReference = ({int adc, double kPa});

/// Per-zone calibration kept separate from the 0–100 load-index pathway.
/// Reference points must be ordered by ADC count. Either pressure direction is
/// supported because the voltage-divider orientation determines polarity.
class ZonePressureCalibration {
  ZonePressureCalibration({
    required this.profileId,
    required this.zone,
    required this.calibratedAt,
    required this.referenceMethod,
    required Iterable<PressureReference> references,
  }) : references = List.unmodifiable(references) {
    if (profileId.trim().isEmpty ||
        zone.trim().isEmpty ||
        referenceMethod.trim().isEmpty ||
        this.references.length < 2) {
      throw ArgumentError(
        'Calibration needs provenance and at least two points.',
      );
    }
    final rising = this.references.last.kPa > this.references.first.kPa;
    PressureReference? previous;
    for (final point in this.references) {
      if (point.adc < 0 ||
          point.adc > 4095 ||
          !point.kPa.isFinite ||
          point.kPa < 0 ||
          (previous != null &&
              (point.adc <= previous.adc ||
                  (rising
                      ? point.kPa <= previous.kPa
                      : point.kPa >= previous.kPa)))) {
        throw ArgumentError(
          'Reference points must be valid and strictly monotonic.',
        );
      }
      previous = point;
    }
  }

  final String profileId;
  final String zone;
  final DateTime calibratedAt;
  final String referenceMethod;
  final List<PressureReference> references;

  /// Returns null outside the characterized range, without clamping.
  double? pressureFor(int adc) {
    if (adc < references.first.adc || adc > references.last.adc) return null;
    for (var i = 1; i < references.length; i++) {
      final right = references[i];
      if (adc > right.adc) continue;
      final left = references[i - 1];
      final ratio = (adc - left.adc) / (right.adc - left.adc);
      return left.kPa + ratio * (right.kPa - left.kPa);
    }
    return null;
  }
}
