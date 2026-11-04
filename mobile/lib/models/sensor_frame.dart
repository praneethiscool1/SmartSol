import 'sensor_zone.dart';

/// One ordered eight-zone observation.
///
/// Values are normalized load indices on a 0--100 scale. They are not kPa,
/// calibrated force, a diagnosis, or a clinical measurement.
class SensorFrame {
  SensorFrame({
    required this.timestamp,
    required this.sequence,
    required List<double> loads,
    this.isSimulated = true,
    this.generationElapsed,
    this.receivedAt,
    this.scheduledTick,
  }) : loads = List<double>.unmodifiable(loads) {
    if (loads.length != SensorZone.values.length) {
      throw ArgumentError.value(
        loads.length,
        'loads.length',
        'Exactly ${SensorZone.values.length} values are required.',
      );
    }
  }

  final DateTime timestamp;
  final int sequence;
  final List<double> loads;
  final bool isSimulated;
  final Duration? generationElapsed;
  final DateTime? receivedAt;
  final int? scheduledTick;

  SensorFrame withReceivedAt(DateTime receivedAt) => SensorFrame(
    timestamp: timestamp,
    sequence: sequence,
    loads: loads,
    isSimulated: isSimulated,
    generationElapsed: generationElapsed,
    receivedAt: receivedAt,
    scheduledTick: scheduledTick,
  );

  double valueFor(SensorZone zone) => loads[zone.index];

  double get meanLoad =>
      loads.reduce((sum, value) => sum + value) / loads.length;
}
