import '../models/sensor_frame.dart';
import 'sensor_data_source.dart';

/// Reserved adapter for the future ESP32 BLE protocol.
///
/// It is intentionally non-functional: no device scan, connection, or packet
/// parsing is attempted while hardware is unavailable.
class BleSensorDataSource implements SensorDataSource {
  final Stream<SensorFrame> _frames = const Stream<SensorFrame>.empty();

  @override
  Stream<SensorFrame> get frames => _frames;

  @override
  SensorStreamStatus get status => SensorStreamStatus.idle;

  @override
  bool get isSimulated => false;

  @override
  Future<void> start() => Future<void>.error(
    UnsupportedError('BLE is not implemented in the simulated-data MVP.'),
  );

  @override
  Future<void> pause() async {}

  @override
  Future<void> resume() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}
