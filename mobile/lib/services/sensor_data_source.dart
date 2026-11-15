import '../models/sensor_frame.dart';

enum SensorStreamStatus { idle, streaming, paused }

/// Hardware-independent stream boundary.
///
/// The UI and recorder use this contract. A BLE implementation can later emit
/// the same ordered frames without changing screens, analytics, or storage.
abstract class SensorDataSource {
  Stream<SensorFrame> get frames;
  SensorStreamStatus get status;
  bool get isSimulated => true;

  Future<void> start();
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> dispose();
}
