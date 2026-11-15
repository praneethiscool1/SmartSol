import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/sensor_frame.dart';
import '../models/session_pipeline_diagnostics.dart';
import '../models/walking_session.dart';
import '../repositories/session_repository.dart';
import '../services/analytics_service.dart';
import '../services/insight_service.dart';
import '../services/personal_baseline_service.dart';
import '../services/sensor_data_source.dart';
import '../services/simulated_sensor_data_source.dart';

enum SessionPhase { idle, recording, paused, saving }

/// Owns the active recording independently of screen navigation.
class SessionController extends ChangeNotifier {
  factory SessionController({
    required SessionRepository repository,
    required SensorDataSource sensorSource,
    AnalyticsService analytics = const AnalyticsService(),
    InsightService insights = const InsightService(),
    Duration uiNotificationInterval = const Duration(milliseconds: 33),
  }) => SessionController._(
    repository,
    sensorSource,
    analytics,
    insights,
    uiNotificationInterval,
  );

  SessionController._(
    this._repository,
    this._sensorSource,
    this._analytics,
    this._insights,
    this._uiNotificationInterval,
  );

  final SessionRepository _repository;
  final SensorDataSource _sensorSource;
  final AnalyticsService _analytics;
  final InsightService _insights;
  final Duration _uiNotificationInterval;

  StreamSubscription<SensorFrame>? _frameSubscription;
  Timer? _uiThrottleTimer;
  DateTime? _lastUiNotificationAt;
  bool _hasPendingUiUpdate = false;
  final List<SensorFrame> _frames = <SensorFrame>[];
  List<WalkingSession> _history = <WalkingSession>[];
  DateTime? _startedAt;
  final Stopwatch _activeStopwatch = Stopwatch();
  Duration _completedActiveDuration = Duration.zero;
  SensorFrame? _currentFrame;
  WalkingSession? _lastCompletedSession;
  SessionPhase _phase = SessionPhase.idle;
  bool _isLoading = true;
  String? _errorMessage;

  // Pipeline counters across Stages D, E, and F
  int _framesReceived = 0;
  int _framesAccepted = 0;
  int _framesPersisted = 0;

  int get framesReceived => _framesReceived;
  int get framesAccepted => _framesAccepted;
  int get framesPersisted => _framesPersisted;

  SessionPhase get phase => _phase;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  SensorFrame? get currentFrame => _currentFrame;
  WalkingSession? get lastCompletedSession => _lastCompletedSession;
  List<WalkingSession> get history =>
      List<WalkingSession>.unmodifiable(_history);
  bool get hasActiveSession =>
      _phase == SessionPhase.recording || _phase == SessionPhase.paused;

  /// High-resolution monotonic active recording duration.
  Duration get activeDuration => _activeStopwatch.elapsed;

  Future<void> initialize() async {
    try {
      await _repository.initialize();
      await refreshHistory();
    } catch (error) {
      _errorMessage = 'Unable to open local session storage: $error';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshHistory() async {
    try {
      _history = await _repository.fetchSummaries();
      _errorMessage = null;
    } catch (error) {
      _errorMessage = 'Unable to read local session history: $error';
    }
    notifyListeners();
  }

  Future<bool> start() async {
    if (_phase != SessionPhase.idle) {
      return false;
    }
    _errorMessage = null;
    _frames.clear();
    _currentFrame = null;
    _framesReceived = 0;
    _framesAccepted = 0;
    _framesPersisted = 0;
    _activeStopwatch.reset();
    _activeStopwatch.start();
    _completedActiveDuration = Duration.zero;
    _startedAt = DateTime.now();
    try {
      _frameSubscription = _sensorSource.frames.listen(
        _onFrame,
        onError: (Object error, StackTrace stackTrace) {
          _errorMessage = 'Sensor stream error: $error';
          notifyListeners();
        },
      );
      await _sensorSource.start();
      _phase = SessionPhase.recording;
      notifyListeners();
      return true;
    } catch (error) {
      _activeStopwatch.stop();
      await _frameSubscription?.cancel();
      _frameSubscription = null;
      _phase = SessionPhase.idle;
      _errorMessage = 'Unable to start the session: $error';
      notifyListeners();
      return false;
    }
  }

  Future<void> pause() async {
    if (_phase != SessionPhase.recording) {
      return;
    }
    _activeStopwatch.stop();
    _completedActiveDuration = _activeStopwatch.elapsed;
    await _sensorSource.pause();
    _phase = SessionPhase.paused;
    _flushUiNotification();
    notifyListeners();
  }

  Future<void> resume() async {
    if (_phase != SessionPhase.paused) {
      return;
    }
    await _sensorSource.resume();
    _activeStopwatch.start();
    _phase = SessionPhase.recording;
    _flushUiNotification();
    notifyListeners();
  }

  Future<WalkingSession?> stop() async {
    if (_phase != SessionPhase.recording && _phase != SessionPhase.paused) {
      return null;
    }
    _activeStopwatch.stop();
    _completedActiveDuration = _activeStopwatch.elapsed;
    _phase = SessionPhase.saving;
    _flushUiNotification();
    notifyListeners();

    try {
      await _sensorSource.stop();
      await _frameSubscription?.cancel();
      _frameSubscription = null;
      final endedAt = DateTime.now();
      final startedAt = _startedAt ?? endedAt;
      final metrics = await _analytics.calculateAsync(
        frames: _frames,
        activeDuration: _completedActiveDuration,
      );

      // Build pipeline diagnostics across Stages A - F
      final source = _sensorSource;
      final simSource = source is SimulatedSensorDataSource ? source : null;
      final activeMs = _completedActiveDuration.inMilliseconds;
      final scheduledTicks = activeMs > 0 ? (activeMs ~/ 20) : 0;
      final callbacksExecuted = simSource != null &&
              simSource.callbacksExecuted >= _framesAccepted
          ? simSource.callbacksExecuted
          : _framesAccepted;
      final framesGenerated = simSource != null &&
              simSource.framesGenerated >= _framesAccepted
          ? simSource.framesGenerated
          : _framesAccepted;
      final framesEmitted = simSource != null &&
              simSource.framesEmitted >= _framesAccepted
          ? simSource.framesEmitted
          : _framesAccepted;

      final intervalStats = SamplingIntervalStats.compute(
        _frames,
        configuredIntervalMs: 20,
      );

      final firstToLastSpanMs = _frames.length >= 2
          ? _frames.last.timestamp
              .difference(_frames.first.timestamp)
              .inMilliseconds
          : null;
      final firstToLastSpanFrequencyHz =
          firstToLastSpanMs != null && firstToLastSpanMs > 0
              ? ((_frames.length - 1) * 1000.0) / firstToLastSpanMs
              : null;

      final diagnostics = SessionPipelineDiagnostics(
        targetFrequencyHz: 50.0,
        configuredIntervalMs: 20,
        scheduledTicks: scheduledTicks,
        callbacksExecuted: callbacksExecuted,
        framesGenerated: framesGenerated,
        framesEmitted: framesEmitted,
        framesReceived: _framesReceived,
        framesAccepted: _framesAccepted,
        framesPersisted: _frames.length,
        activeDurationMs: activeMs,
        observedFrequencyHz: activeMs > 0
            ? (_framesAccepted * 1000.0) / activeMs
            : 0.0,
        firstToLastSpanMs: firstToLastSpanMs,
        firstToLastSpanFrequencyHz: firstToLastSpanFrequencyHz,
        intervalStats: intervalStats,
      );

      final saved = await _repository.save(
        WalkingSession(
          id: null,
          startedAt: startedAt,
          endedAt: endedAt,
          activeDuration: _completedActiveDuration,
          isSimulated: _sensorSource.isSimulated,
          frames: List<SensorFrame>.unmodifiable(_frames),
          metrics: metrics,
          diagnostics: diagnostics,
        ),
      );
      _framesPersisted = saved.frames.length;
      _lastCompletedSession = saved;
      _history = <WalkingSession>[saved, ..._history];
      _phase = SessionPhase.idle;
      notifyListeners();
      return saved;
    } catch (error) {
      _phase = SessionPhase.idle;
      _errorMessage = 'Unable to save this session: $error';
      notifyListeners();
      return null;
    }
  }

  Future<WalkingSession?> loadSession(int id) => _repository.load(id);

  Future<void> deleteSession(int id) async {
    try {
      await _repository.delete(id);
      _history = _history.where((session) => session.id != id).toList();
      notifyListeners();
    } catch (error) {
      _errorMessage = 'Unable to delete this session: $error';
      notifyListeners();
    }
  }

  Future<void> clearAllSessions() async {
    try {
      final ids = _history
          .map((session) => session.id)
          .whereType<int>()
          .toList(growable: false);
      for (final id in ids) {
        await _repository.delete(id);
      }
      _history = <WalkingSession>[];
      notifyListeners();
    } catch (error) {
      _errorMessage = 'Unable to clear session storage: $error';
      notifyListeners();
    }
  }

  List<Insight> insightsFor(WalkingSession session) {
    final priorSessions = _history.where(
      (candidate) => candidate.id != session.id,
    );
    final comparison = const PersonalBaselineService().compareMeanLoad(
      session,
      priorSessions,
    );
    return _insights.build(session.metrics, baselineComparison: comparison);
  }

  void _onFrame(SensorFrame frame) {
    // Stage D: Session controller receives the frame
    _framesReceived++;

    if (_phase != SessionPhase.recording) return;

    // Stage E: Frame is accepted into the active recording buffer
    final stamped = frame.receivedAt == null
        ? frame.withReceivedAt(DateTime.now())
        : frame;
    _frames.add(stamped);
    _framesAccepted++;
    _currentFrame = stamped;

    // Display: Throttle UI listener notifications to prevent widget thrashing
    _scheduleUiNotification();
  }

  void _scheduleUiNotification() {
    if (_uiNotificationInterval == Duration.zero) {
      notifyListeners();
      return;
    }

    final now = DateTime.now();
    if (_lastUiNotificationAt == null ||
        now.difference(_lastUiNotificationAt!) >= _uiNotificationInterval) {
      _lastUiNotificationAt = now;
      _hasPendingUiUpdate = false;
      _uiThrottleTimer?.cancel();
      _uiThrottleTimer = null;
      notifyListeners();
    } else {
      _hasPendingUiUpdate = true;
      if (_uiThrottleTimer == null || !_uiThrottleTimer!.isActive) {
        final elapsed = now.difference(_lastUiNotificationAt!);
        final remaining = _uiNotificationInterval - elapsed;
        _uiThrottleTimer = Timer(
          remaining > Duration.zero ? remaining : Duration.zero,
          () {
            _uiThrottleTimer = null;
            if (_hasPendingUiUpdate && _phase == SessionPhase.recording) {
              _hasPendingUiUpdate = false;
              _lastUiNotificationAt = DateTime.now();
              notifyListeners();
            }
          },
        );
      }
    }
  }

  void _flushUiNotification() {
    _uiThrottleTimer?.cancel();
    _uiThrottleTimer = null;
    _hasPendingUiUpdate = false;
    _lastUiNotificationAt = null;
  }

  @override
  void dispose() {
    _flushUiNotification();
    _frameSubscription?.cancel();
    _sensorSource.dispose();
    _repository.close();
    super.dispose();
  }
}
