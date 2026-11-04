import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/sensor_data_source.dart';

void main() {
  test(
    'controller records, pauses, resumes, saves, and deletes a demo',
    () async {
      final source = _ManualSensorDataSource();
      final controller = SessionController(
        repository: SessionRepository(InMemorySessionStorage()),
        sensorSource: source,
      );
      await controller.initialize();

      expect(await controller.start(), isTrue);
      expect(await controller.start(), isFalse);
      source.emit(_frame(0));

      await controller.pause();
      expect(controller.phase, SessionPhase.paused);
      source.emit(_frame(1));

      await controller.resume();
      source.emit(_frame(2));
      final saved = await controller.stop();

      expect(saved, isNotNull);
      expect(saved!.isSimulated, isTrue);
      expect(saved.frames, hasLength(2));
      expect(controller.history, hasLength(1));

      await controller.deleteSession(saved.id!);
      expect(controller.history, isEmpty);
      controller.dispose();
    },
  );
}

SensorFrame _frame(int sequence) => SensorFrame(
  timestamp: DateTime(
    2026,
    10,
    16,
    10,
  ).add(Duration(milliseconds: sequence * 100)),
  sequence: sequence,
  loads: List<double>.filled(8, 10 + sequence.toDouble()),
);

class _ManualSensorDataSource implements SensorDataSource {
  final StreamController<SensorFrame> _controller =
      StreamController<SensorFrame>.broadcast(sync: true);
  SensorStreamStatus _status = SensorStreamStatus.idle;

  @override
  Stream<SensorFrame> get frames => _controller.stream;

  @override
  SensorStreamStatus get status => _status;

  void emit(SensorFrame frame) => _controller.add(frame);

  @override
  Future<void> start() async {
    _status = SensorStreamStatus.streaming;
  }

  @override
  Future<void> pause() async {
    _status = SensorStreamStatus.paused;
  }

  @override
  Future<void> resume() async {
    _status = SensorStreamStatus.streaming;
  }

  @override
  Future<void> stop() async {
    _status = SensorStreamStatus.idle;
  }

  @override
  Future<void> dispose() => _controller.close();
}
