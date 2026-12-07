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
          // Acknowledge on the frame port so every earlier frame is delivered first.
          params.mainSendPort.send(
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
      StreamController<SensorFrame>.broadcast(sync: true);

  // Background Isolate state
  Isolate? _isolate;
  ReceivePort? _receivePort;
  StreamSubscription<dynamic>? _receivePortSubscription;
  SendPort? _commandPort;
  Completer<void>? _stopAcknowledged;
  Future<void>? _stopWork;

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
  double get targetFrequencyHz => _sampleInterval.inMilliseconds > 0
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
  bool get isSimulated => true;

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
          _stopAcknowledged?.complete();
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
  Future<void> stop() => _stopWork ??= _stop().whenComplete(() {
    _stopWork = null;
  });

  Future<void> _stop() async {
    if (_status == SensorStreamStatus.idle) return;
    try {
      if (useBackgroundIsolate && _commandPort != null) {
        final acknowledgement = Completer<void>();
        _stopAcknowledged = acknowledgement;
        _commandPort!.send(const _SimulatorCommand(_SimulatorCommandType.stop));
        await acknowledgement.future.timeout(const Duration(milliseconds: 300));
      }
    } finally {
      _activeStopwatch.stop();
      _stopAcknowledged = null;
      await _receivePortSubscription?.cancel();
      _receivePortSubscription = null;
      _receivePort?.close();
      _receivePort = null;
      _commandPort = null;
      _isolate?.kill();
      _isolate = null;
      _inlineTimer?.cancel();
      _inlineTimer = null;
      _status = SensorStreamStatus.idle;
      _streamStartTime = null;
    }
  }

  @override
  Future<void> dispose() async {
    try {
      await stop();
    } on TimeoutException {
      // Stop already released the isolate and timer. There is no session to save here.
    } finally {
      await _controller.close();
    }
  }

  /// Evaluates the correlated eight-zone waveform for a given elapsed duration.
  static SensorFrame calculateWaveformFrame(
    Duration elapsed, {
    int sequence = 0,
    DateTime? timestamp,
    int? scheduledTick,
    Duration? generationElapsed,
  }) {
    // One full stride of the instrumented foot: ~60% stance (foot on the
    // ground) followed by ~40% swing (foot in the air, zero load).
    const stepPeriodMs = 1080;
    const stanceFraction = 0.60;
    final milliseconds = elapsed.inMilliseconds;
    final phase = (milliseconds % stepPeriodMs) / stepPeriodMs;
    final stepNumber = milliseconds ~/ stepPeriodMs;
    final stepVariation = 0.95 + 0.07 * sin(stepNumber * 1.71);

    final inStance = phase < stanceFraction;
    // 0..1 position inside stance (heel strike -> toe-off).
    final s = inStance ? phase / stanceFraction : 0.0;

    // Smooth ramp in/out so load rises at heel strike and drops at toe-off
    // instead of jumping.
    double smoothstep(double edge0, double edge1, double x) {
      final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
      return t * t * (3 - 2 * t);
    }

    final envelope = inStance
        ? smoothstep(0.0, 0.05, s) * (1 - smoothstep(0.93, 1.0, s))
        : 0.0;

    // Each zone peaks at its own moment of stance. Amplitudes are load-index
    // points chosen for demonstration only; they are not calibrated pressure
    // measurements or reference values for healthy walking.
    double zone(double center, double width, double amplitude, int index) {
      final distance = s - center;
      final peak =
          amplitude * exp(-(distance * distance) / (2 * width * width));
      final signal = peak * stepVariation * envelope;
      // Tiny sensor texture, only while the foot is loaded.
      final texture =
          1.1 * sin(sequence * 0.61 + index * 1.37) * min(1.0, signal / 5);
      return (signal + texture).clamp(0, 100).toDouble();
    }

    return SensorFrame(
      timestamp: timestamp ?? DateTime.now(),
      sequence: sequence,
      scheduledTick: scheduledTick,
      generationElapsed: generationElapsed ?? elapsed,
      loads: <double>[
        zone(0.10, 0.075, 68, 0), // heel medial
        zone(0.12, 0.075, 62, 1), // heel lateral
        zone(0.34, 0.130, 26, 2), // lateral midfoot
        zone(0.66, 0.115, 55, 3), // MTH1
        zone(0.62, 0.115, 84, 4), // MTH2-3
        zone(0.50, 0.110, 42, 5), // MTH5
        zone(0.82, 0.095, 74, 6), // big toe
        zone(0.78, 0.095, 30, 7), // toes 2-4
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
