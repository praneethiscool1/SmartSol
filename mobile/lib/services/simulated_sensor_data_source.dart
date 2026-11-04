import 'dart:async';
import 'dart:isolate';
import 'dart:math';

import '../models/sensor_frame.dart';
import 'sensor_data_source.dart';

/// Communication DTO for initializing the simulator isolate.
class _SimulatorInitParams {
  const _SimulatorInitParams({
    required this.mainSendPort,
    required this.sampleInterval,
    required this.streamStartTime,
  });

  final SendPort mainSendPort;
  final Duration sampleInterval;
  final DateTime streamStartTime;
}

enum _SimulatorCommandType { pause, resume, stop }

class _SimulatorCommand {
  const _SimulatorCommand(this.type, [this.replyPort]);
  final _SimulatorCommandType type;
  final SendPort? replyPort;
}

class _SimulatorStatsMessage {
  const _SimulatorStatsMessage({
    required this.callbacksExecuted,
    required this.framesGenerated,
    required this.framesEmitted,
    required this.activeElapsedMs,
  });

  final int callbacksExecuted;
  final int framesGenerated;
  final int framesEmitted;
  final int activeElapsedMs;
}

/// The entry point for the background Dart isolate.
///
/// Runs its periodic timer and frame generation completely off the Flutter UI
/// thread, ensuring uninterrupted 50 Hz acquisition unaffected by UI layout,
/// animation, or CustomPainter repainting.
void _simulatorIsolateEntryPoint(_SimulatorInitParams params) {
  final commandPort = ReceivePort();
  params.mainSendPort.send(commandPort.sendPort);

  final stopwatch = Stopwatch()..start();
  var sequence = 0;
  var callbacksExecuted = 0;
  var framesGenerated = 0;
  var framesEmitted = 0;
  Timer? timer;

  void startTimer() {
    timer?.cancel();
    timer = Timer.periodic(params.sampleInterval, (_) {
      callbacksExecuted++;
      final elapsed = stopwatch.elapsed;
      final timestamp = params.streamStartTime.add(elapsed);

      final frame = SimulatedSensorDataSource.calculateWaveformFrame(
        elapsed,
        sequence: sequence++,
        timestamp: timestamp,
        generationElapsed: elapsed,
      );
      framesGenerated++;
      params.mainSendPort.send(frame);
      framesEmitted++;
    });
  }

  startTimer();

  commandPort.listen((message) {
    if (message is _SimulatorCommand) {
      switch (message.type) {
        case _SimulatorCommandType.pause:
          timer?.cancel();
          timer = null;
          stopwatch.stop();
          message.replyPort?.send(
            _SimulatorStatsMessage(
              callbacksExecuted: callbacksExecuted,
              framesGenerated: framesGenerated,
              framesEmitted: framesEmitted,
              activeElapsedMs: stopwatch.elapsedMilliseconds,
            ),
          );
          break;
        case _SimulatorCommandType.resume:
          stopwatch.start();
          startTimer();
          message.replyPort?.send(true);
          break;
        case _SimulatorCommandType.stop:
          timer?.cancel();
          timer = null;
          stopwatch.stop();
          message.replyPort?.send(
            _SimulatorStatsMessage(
              callbacksExecuted: callbacksExecuted,
              framesGenerated: framesGenerated,
              framesEmitted: framesEmitted,
              activeElapsedMs: stopwatch.elapsedMilliseconds,
            ),
          );
          commandPort.close();
          Isolate.current.kill();
          break;
      }
    }
  });
}

/// Produces a correlated heel-strike -> mid-stance -> forefoot -> toe-off
/// waveform. It is deliberately deterministic enough for tests and never
/// represents a real sensor or person.
///
/// Runs on a dedicated background Dart Isolate by default to guarantee 50 Hz
/// acquisition independent of Flutter UI frame rendering.
class SimulatedSensorDataSource implements SensorDataSource {
  SimulatedSensorDataSource({
    Duration? sampleInterval,
    this.useBackgroundIsolate = true,
  }) : _sampleInterval = sampleInterval ?? const Duration(milliseconds: 20);

  final Duration _sampleInterval;
  final bool useBackgroundIsolate;
  final StreamController<SensorFrame> _controller =
      StreamController<SensorFrame>.broadcast();

  // Background Isolate state
  Isolate? _isolate;
  ReceivePort? _receivePort;
  StreamSubscription<dynamic>? _receivePortSubscription;
  SendPort? _commandPort;

  // Fallback inline timer state (when useBackgroundIsolate == false)
  Timer? _inlineTimer;
  int _inlineSequence = 0;

  SensorStreamStatus _status = SensorStreamStatus.idle;
  DateTime? _streamStartTime;
  final Stopwatch _activeStopwatch = Stopwatch();

  // Diagnostic counters
  int _callbacksExecuted = 0;
  int _framesGenerated = 0;
  int _framesEmitted = 0;

  Duration get sampleInterval => _sampleInterval;
  double get targetFrequencyHz =>
      _sampleInterval.inMilliseconds > 0
          ? 1000.0 / _sampleInterval.inMilliseconds
          : 0.0;

  /// Total scheduled sampling periods elapsed during active streaming:
  /// (activeDurationMs ~/ sampleIntervalMs).
  int get scheduledTicks {
    final activeMs = activeElapsed.inMilliseconds;
    if (_sampleInterval.inMilliseconds <= 0) return 0;
    return activeMs ~/ _sampleInterval.inMilliseconds;
  }

  /// Number of times the timer callback has actually executed.
  int get callbacksExecuted => _callbacksExecuted;

  /// Number of frames generated by calculateWaveformFrame().
  int get framesGenerated => _framesGenerated;

  /// Number of frames emitted to the stream.
  int get framesEmitted => _framesEmitted;

  /// Monotonic duration that streaming has been active (excluding pauses).
  Duration get activeElapsed => _activeStopwatch.elapsed;

  @override
  Stream<SensorFrame> get frames => _controller.stream;

  @override
  SensorStreamStatus get status => _status;

  @override
  Future<void> start() async {
    if (_status != SensorStreamStatus.idle) return;
    _inlineSequence = 0;
    _callbacksExecuted = 0;
    _framesGenerated = 0;
    _framesEmitted = 0;
    _streamStartTime = DateTime.now();
    _activeStopwatch.reset();
    _activeStopwatch.start();

    if (useBackgroundIsolate) {
      _receivePort = ReceivePort();
      final handshakeCompleter = Completer<SendPort>();

      _receivePortSubscription = _receivePort!.listen((message) {
        if (message is SendPort) {
          if (!handshakeCompleter.isCompleted) {
            handshakeCompleter.complete(message);
          }
        } else if (message is SensorFrame) {
          _callbacksExecuted = message.sequence + 1;
          _framesGenerated = message.sequence + 1;
          _framesEmitted++;
          _controller.add(message);
        } else if (message is _SimulatorStatsMessage) {
          _callbacksExecuted = message.callbacksExecuted;
          _framesGenerated = message.framesGenerated;
          _framesEmitted = message.framesEmitted;
        }
      });

      _isolate = await Isolate.spawn(
        _simulatorIsolateEntryPoint,
        _SimulatorInitParams(
          mainSendPort: _receivePort!.sendPort,
          sampleInterval: _sampleInterval,
          streamStartTime: _streamStartTime!,
        ),
      );

      _commandPort = await handshakeCompleter.future;
    } else {
      _startInlineTimer();
    }

    _status = SensorStreamStatus.streaming;
  }

  @override
  Future<void> pause() async {
    if (_status != SensorStreamStatus.streaming) return;
    _activeStopwatch.stop();

    if (useBackgroundIsolate && _commandPort != null) {
      final replyPort = ReceivePort();
      _commandPort!.send(
        _SimulatorCommand(_SimulatorCommandType.pause, replyPort.sendPort),
      );
      try {
        final reply = await replyPort.first.timeout(
          const Duration(milliseconds: 300),
        );
        if (reply is _SimulatorStatsMessage) {
          _callbacksExecuted = reply.callbacksExecuted;
          _framesGenerated = reply.framesGenerated;
          _framesEmitted = reply.framesEmitted;
        }
      } catch (_) {
      } finally {
        replyPort.close();
      }
    } else {
      _inlineTimer?.cancel();
      _inlineTimer = null;
    }

    _status = SensorStreamStatus.paused;
  }

  @override
  Future<void> resume() async {
    if (_status != SensorStreamStatus.paused) return;
    _activeStopwatch.start();

    if (useBackgroundIsolate && _commandPort != null) {
      final replyPort = ReceivePort();
      _commandPort!.send(
        _SimulatorCommand(_SimulatorCommandType.resume, replyPort.sendPort),
      );
      try {
        await replyPort.first.timeout(const Duration(milliseconds: 300));
      } catch (_) {
      } finally {
        replyPort.close();
      }
    } else {
      _startInlineTimer();
    }

    _status = SensorStreamStatus.streaming;
  }

  @override
  Future<void> stop() async {
    if (_status == SensorStreamStatus.idle) return;
    _activeStopwatch.stop();

    if (useBackgroundIsolate) {
      if (_commandPort != null) {
        final replyPort = ReceivePort();
        _commandPort!.send(
          _SimulatorCommand(_SimulatorCommandType.stop, replyPort.sendPort),
        );
        try {
          final reply = await replyPort.first.timeout(
            const Duration(milliseconds: 300),
          );
          if (reply is _SimulatorStatsMessage) {
            _callbacksExecuted = reply.callbacksExecuted;
            _framesGenerated = reply.framesGenerated;
            _framesEmitted = reply.framesEmitted;
          }
        } catch (_) {
        } finally {
          replyPort.close();
        }
      }
      await _receivePortSubscription?.cancel();
      _receivePortSubscription = null;
      _receivePort?.close();
      _receivePort = null;
      _commandPort = null;
      _isolate?.kill();
      _isolate = null;
    } else {
      _inlineTimer?.cancel();
      _inlineTimer = null;
    }

    _status = SensorStreamStatus.idle;
    _streamStartTime = null;
  }

  @override
  Future<void> dispose() async {
    await stop();
    await _controller.close();
  }

  /// Evaluates the correlated eight-zone waveform for a given elapsed duration.
  static SensorFrame calculateWaveformFrame(
    Duration elapsed, {
    int sequence = 0,
    DateTime? timestamp,
    int? scheduledTick,
    Duration? generationElapsed,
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
      scheduledTick: scheduledTick,
      generationElapsed: generationElapsed ?? elapsed,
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

  /// Exposed for deterministic unit tests and visual waveform inspection.
  SensorFrame frameAt(
    Duration elapsed, {
    int sequence = 0,
    DateTime? timestamp,
    int? scheduledTick,
    Duration? generationElapsed,
  }) => calculateWaveformFrame(
    elapsed,
    sequence: sequence,
    timestamp: timestamp,
    scheduledTick: scheduledTick,
    generationElapsed: generationElapsed,
  );

  void _startInlineTimer() {
    _inlineTimer = Timer.periodic(_sampleInterval, (timer) {
      _callbacksExecuted++;
      final elapsed = _activeStopwatch.elapsed;
      final actualTimestamp = _streamStartTime != null
          ? _streamStartTime!.add(elapsed)
          : DateTime.now();

      final frame = calculateWaveformFrame(
        elapsed,
        sequence: _inlineSequence++,
        timestamp: actualTimestamp,
        scheduledTick: timer.tick,
        generationElapsed: elapsed,
      );
      _framesGenerated++;
      _controller.add(frame);
      _framesEmitted++;
    });
  }
}
