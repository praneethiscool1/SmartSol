import 'dart:async';
import 'dart:math';

import '../models/sensor_frame.dart';
import 'sensor_data_source.dart';

/// Produces a correlated heel-strike -> mid-stance -> forefoot -> toe-off
/// waveform. It is deliberately deterministic enough for tests and never
/// represents a real sensor or person.
class SimulatedSensorDataSource implements SensorDataSource {
  SimulatedSensorDataSource({Duration? sampleInterval})
    : _sampleInterval = sampleInterval ?? const Duration(milliseconds: 20);

  final Duration _sampleInterval;
  final StreamController<SensorFrame> _controller =
      StreamController<SensorFrame>.broadcast();

  Timer? _timer;
  Duration _elapsed = Duration.zero;
  int _sequence = 0;
  SensorStreamStatus _status = SensorStreamStatus.idle;
  DateTime? _streamStartTime;

  Duration get sampleInterval => _sampleInterval;
  double get targetFrequencyHz =>
      _sampleInterval.inMilliseconds > 0
          ? 1000.0 / _sampleInterval.inMilliseconds
          : 0.0;

  @override
  Stream<SensorFrame> get frames => _controller.stream;

  @override
  SensorStreamStatus get status => _status;

  @override
  Future<void> start() async {
    if (_status != SensorStreamStatus.idle) return;
    _elapsed = Duration.zero;
    _sequence = 0;
    _streamStartTime = DateTime.now();
    _status = SensorStreamStatus.streaming;
    _startTimer();
  }

  @override
  Future<void> pause() async {
    if (_status != SensorStreamStatus.streaming) return;
    _timer?.cancel();
    _timer = null;
    _status = SensorStreamStatus.paused;
  }

  @override
  Future<void> resume() async {
    if (_status != SensorStreamStatus.paused) return;
    _status = SensorStreamStatus.streaming;
    _startTimer();
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    _status = SensorStreamStatus.idle;
    _streamStartTime = null;
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _controller.close();
  }

  /// Exposed for deterministic unit tests and visual waveform inspection.
  SensorFrame frameAt(
    Duration elapsed, {
    int sequence = 0,
    DateTime? timestamp,
  }) {
    const stepPeriodMs = 1080;
    final milliseconds = elapsed.inMilliseconds;
    final phase = (milliseconds % stepPeriodMs) / stepPeriodMs;
    final stepNumber = milliseconds ~/ stepPeriodMs;
    final stepVariation = 0.94 + 0.08 * sin(stepNumber * 1.71);

    double bell(double center, double width, double amplitude) {
      final distance = phase - center;
      return amplitude * exp(-(distance * distance) / (2 * width * width));
    }

    final heel = bell(0.12, 0.095, 72) * stepVariation;
    final midfoot = bell(0.36, 0.13, 45) * stepVariation;
    final forefoot = bell(0.62, 0.13, 70) * stepVariation;
    final toeOff = bell(0.84, 0.085, 78) * stepVariation;

    double value(double base, double signal, int zone) {
      final correlatedTexture = 2.2 * sin(sequence * 0.61 + zone * 1.37);
      return (base + signal + correlatedTexture).clamp(0, 100).toDouble();
    }

    return SensorFrame(
      timestamp: timestamp ?? DateTime.now(),
      sequence: sequence,
      loads: <double>[
        value(3, heel * 0.86 + midfoot * 0.08, 0),
        value(3, heel + midfoot * 0.18, 1),
        value(2, midfoot + heel * 0.12, 2),
        value(2, forefoot * 0.68 + toeOff * 0.28, 3),
        value(2, forefoot + toeOff * 0.40, 4),
        value(2, forefoot * 0.72 + toeOff * 0.18, 5),
        value(2, toeOff + forefoot * 0.25, 6),
        value(2, toeOff * 0.64 + forefoot * 0.36, 7),
      ],
    );
  }

  void _startTimer() {
    _timer = Timer.periodic(_sampleInterval, (_) {
      final frameTime = _streamStartTime != null
          ? _streamStartTime!.add(_elapsed)
          : DateTime.now();
      final frame = frameAt(
        _elapsed,
        sequence: _sequence++,
        timestamp: frameTime,
      );
      _controller.add(frame);
      _elapsed += _sampleInterval;
    });
  }
}
