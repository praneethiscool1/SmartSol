import 'sensor_frame.dart';
import 'session_metrics.dart';
import 'session_pipeline_diagnostics.dart';

/// An immutable completed recording. Active recording state lives in the
/// SessionController so navigation cannot accidentally create duplicate sessions.
class WalkingSession {
  const WalkingSession({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.activeDuration,
    required this.isSimulated,
    required this.frames,
    required this.metrics,
    this.diagnostics,
    this.context = const <String, String>{},
  });

  final Map<String, String> context;
  final int? id;
  final DateTime startedAt;
  final DateTime endedAt;
  final Duration activeDuration;
  final bool isSimulated;
  final List<SensorFrame> frames;
  final SessionMetrics metrics;
  final SessionPipelineDiagnostics? diagnostics;

  /// Calculates the actual measured acquisition rate in Hz based on recorded frames
  /// and active recording duration: (sampleCount * 1000) / activeDurationMs.
  double? get observedFrequencyHz {
    final ms = activeDuration.inMilliseconds;
    if (ms <= 0 || metrics.sampleCount <= 0) return null;
    return (metrics.sampleCount * 1000.0) / ms;
  }

  /// Calculates the acquisition rate based on the span between the first and last frame timestamps.
  double? get firstToLastSpanFrequencyHz {
    if (frames.length < 2) return null;
    final spanMs = frames.last.timestamp
        .difference(frames.first.timestamp)
        .inMilliseconds;
    if (spanMs <= 0) return null;
    return ((frames.length - 1) * 1000.0) / spanMs;
  }

  /// The millisecond span between the first and last frame timestamps.
  int? get firstToLastSpanMs {
    if (frames.length < 2) return null;
    return frames.last.timestamp
        .difference(frames.first.timestamp)
        .inMilliseconds;
  }

  /// Resolves the canonical pipeline diagnostics for this session,
  /// calculating fresh interval statistics directly from [frames] if needed.
  SessionPipelineDiagnostics get effectiveDiagnostics {
    if (diagnostics != null) {
      if (diagnostics!.intervalStats == null && frames.length >= 2) {
        return diagnostics!.copyWithIntervalStats(
          SamplingIntervalStats.compute(frames),
        );
      }
      return diagnostics!;
    }
    return SessionPipelineDiagnostics.fromSession(this);
  }

  WalkingSession withId(int newId) => WalkingSession(
    id: newId,
    startedAt: startedAt,
    endedAt: endedAt,
    activeDuration: activeDuration,
    isSimulated: isSimulated,
    frames: frames,
    metrics: metrics,
    diagnostics: diagnostics,
    context: context,
  );
}
