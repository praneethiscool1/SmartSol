import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/sensor_frame.dart';
import 'centre_of_load_service.dart';

/// Manages interactive playback of recorded sensor frames using actual
/// microsecond timestamps to preserve true historical temporal spacing.
class SessionReplayController extends ChangeNotifier {
  SessionReplayController({
    required List<SensorFrame> frames,
    CentreOfLoadService colService = const CentreOfLoadService(),
  }) : frames = List<SensorFrame>.unmodifiable(frames),
       _colPoints = List<CentreOfLoadPoint?>.unmodifiable(
         frames.map(colService.computeForFrame),
       ) {
    _totalDuration = this.frames.length < 2
        ? Duration.zero
        : this.frames.last.timestamp.difference(this.frames.first.timestamp);
  }

  /// The immutable, chronologically ordered frames to replay.
  final List<SensorFrame> frames;

  /// Precomputed Centre-of-Load points for all frames.
  /// $O(1)$ lookup during 50 Hz replay prevents per-frame recalculation.
  final List<CentreOfLoadPoint?> _colPoints;

  late final Duration _totalDuration;

  int _currentIndex = 0;
  bool _isPlaying = false;
  double _playbackSpeed = 1.0;
  bool _isDisposed = false;

  Timer? _timer;

  // ─── Getters ───────────────────────────────────────────────────────────────

  /// Current zero-based frame index.
  int get currentIndex => _currentIndex;

  /// Total number of frames in the session.
  int get totalFrames => frames.length;

  /// Whether the session contains at least one frame.
  bool get hasFrames => frames.isNotEmpty;

  /// Whether playback is currently active.
  bool get isPlaying => _isPlaying;

  /// Playback speed multiplier (0.5x, 1.0x, 2.0x).
  double get playbackSpeed => _playbackSpeed;

  /// The currently selected frame, or null if session is empty.
  SensorFrame? get currentFrame =>
      frames.isEmpty ? null : frames[_currentIndex];

  /// The instantaneous Centre of Load for the current frame,
  /// or null if in swing/low-load phase (< 5.0 load).
  CentreOfLoadPoint? get currentCol =>
      frames.isEmpty ? null : _colPoints[_currentIndex];

  /// Total duration between the first and last frame.
  Duration get totalDuration => _totalDuration;

  /// Elapsed duration from the first frame to the current frame.
  Duration get currentElapsedDuration {
    if (frames.isEmpty || _currentIndex <= 0) return Duration.zero;
    return frames[_currentIndex].timestamp.difference(frames.first.timestamp);
  }

  /// Playback progress normalized from 0.0 to 1.0.
  double get progress {
    if (frames.length < 2) return 0.0;
    return _currentIndex / (frames.length - 1);
  }

  /// Whether replay has reached the final frame.
  bool get isAtEnd => frames.isNotEmpty && _currentIndex >= frames.length - 1;

  // ─── Playback Controls ─────────────────────────────────────────────────────

  /// Starts playback from the current position. If at the end, resets to 0.
  void play() {
    if (frames.length < 2 || _isDisposed) return;
    if (isAtEnd) {
      _currentIndex = 0;
    }
    _isPlaying = true;
    _scheduleNextFrame();
    notifyListeners();
  }

  /// Pauses playback at the current frame position.
  void pause() {
    if (!_isPlaying) return;
    _timer?.cancel();
    _timer = null;
    _isPlaying = false;
    notifyListeners();
  }

  /// Toggles between playing and paused states.
  void togglePlayPause() {
    if (_isPlaying) {
      pause();
    } else {
      play();
    }
  }

  /// Resets to the first frame and pauses playback.
  void reset() {
    pause();
    if (_currentIndex != 0) {
      _currentIndex = 0;
      notifyListeners();
    }
  }

  /// Steps forward by a single frame and pauses.
  void stepForward() {
    pause();
    if (_currentIndex < frames.length - 1) {
      _currentIndex++;
      notifyListeners();
    }
  }

  /// Steps backward by a single frame and pauses.
  void stepBackward() {
    pause();
    if (_currentIndex > 0) {
      _currentIndex--;
      notifyListeners();
    }
  }

  /// Seeks to a specific frame index.
  void seekToFrame(int index) {
    if (frames.isEmpty) return;
    final target = index.clamp(0, frames.length - 1);
    if (_currentIndex != target) {
      _currentIndex = target;
      if (_isPlaying) {
        _scheduleNextFrame();
      }
      notifyListeners();
    }
  }

  /// Pauses at the recorded frame nearest a detected event's time offset.
  void seekToOffset(Duration offset) {
    if (frames.isEmpty) return;
    pause();
    final target = frames.first.timestamp.add(offset);
    var low = 0;
    var high = frames.length - 1;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (frames[mid].timestamp.isBefore(target)) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    var nearest = low;
    if (low > 0 &&
        frames[low - 1].timestamp.difference(target).inMicroseconds.abs() <=
            frames[low].timestamp.difference(target).inMicroseconds.abs()) {
      nearest = low - 1;
    }
    seekToFrame(nearest);
  }

  /// Seeks to a proportional position between 0.0 and 1.0.
  void seekToProgress(double progressValue) {
    if (frames.isEmpty) return;
    final clamped = progressValue.clamp(0.0, 1.0);
    final targetIndex = ((frames.length - 1) * clamped).round();
    seekToFrame(targetIndex);
  }

  /// Sets the playback speed multiplier (e.g. 0.5, 1.0, 2.0).
  void setPlaybackSpeed(double speed) {
    if (speed <= 0 || _playbackSpeed == speed) return;
    _playbackSpeed = speed;
    if (_isPlaying) {
      _scheduleNextFrame();
    }
    notifyListeners();
  }

  // ─── Internal Timing Loop ──────────────────────────────────────────────────

  void _scheduleNextFrame() {
    _timer?.cancel();
    if (!_isPlaying || _isDisposed || _currentIndex >= frames.length - 1) {
      if (_currentIndex >= frames.length - 1 && _isPlaying) {
        _isPlaying = false;
        notifyListeners();
      }
      return;
    }

    final nextIndex = _currentIndex + 1;
    final currentTimestamp = frames[_currentIndex].timestamp;
    final nextTimestamp = frames[nextIndex].timestamp;
    var deltaUs = nextTimestamp.difference(currentTimestamp).inMicroseconds;
    if (deltaUs <= 0) {
      // Historical or zero-interval guard: default to nominal 20 ms
      deltaUs = 20000;
    }

    final delayUs = (deltaUs / _playbackSpeed).round().clamp(1000, 5000000);
    _timer = Timer(Duration(microseconds: delayUs), _advanceToNextFrame);
  }

  void _advanceToNextFrame() {
    if (!_isPlaying || _isDisposed) return;
    _currentIndex++;

    if (_currentIndex >= frames.length - 1) {
      _isPlaying = false;
      notifyListeners();
    } else {
      notifyListeners();
      _scheduleNextFrame();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }
}
