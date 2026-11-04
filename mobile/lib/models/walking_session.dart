import 'sensor_frame.dart';
import 'session_metrics.dart';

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
  });

  final int? id;
  final DateTime startedAt;
  final DateTime endedAt;
  final Duration activeDuration;
  final bool isSimulated;
  final List<SensorFrame> frames;
  final SessionMetrics metrics;

  /// Calculates the actual measured acquisition rate in Hz based on recorded frames
  /// and active recording duration.
  double? get observedFrequencyHz {
    final ms = activeDuration.inMilliseconds;
    if (ms <= 0 || metrics.sampleCount <= 0) return null;
    return (metrics.sampleCount * 1000.0) / ms;
  }

  WalkingSession withId(int newId) => WalkingSession(
    id: newId,
    startedAt: startedAt,
    endedAt: endedAt,
    activeDuration: activeDuration,
    isSimulated: isSimulated,
    frames: frames,
    metrics: metrics,
  );
}
