import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/sensor_frame.dart';
import '../models/walking_session.dart';
import '../repositories/session_repository.dart';
import '../services/analytics_service.dart';
import '../services/insight_service.dart';
import '../services/personal_baseline_service.dart';
import '../services/sensor_data_source.dart';

enum SessionPhase { idle, recording, paused, saving }

/// Owns the active recording independently of screen navigation.
class SessionController extends ChangeNotifier {
  factory SessionController({
    required SessionRepository repository,
    required SensorDataSource sensorSource,
    AnalyticsService analytics = const AnalyticsService(),
    InsightService insights = const InsightService(),
  }) => SessionController._(repository, sensorSource, analytics, insights);

  SessionController._(
    this._repository,
    this._sensorSource,
    this._analytics,
    this._insights,
  );

  final SessionRepository _repository;
  final SensorDataSource _sensorSource;
  final AnalyticsService _analytics;
  final InsightService _insights;

  StreamSubscription<SensorFrame>? _frameSubscription;
  final List<SensorFrame> _frames = <SensorFrame>[];
  List<WalkingSession> _history = <WalkingSession>[];
  DateTime? _startedAt;
  DateTime? _activeSegmentStartedAt;
  Duration _completedActiveDuration = Duration.zero;
  SensorFrame? _currentFrame;
  WalkingSession? _lastCompletedSession;
  SessionPhase _phase = SessionPhase.idle;
  bool _isLoading = true;
  String? _errorMessage;

  SessionPhase get phase => _phase;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  SensorFrame? get currentFrame => _currentFrame;
  WalkingSession? get lastCompletedSession => _lastCompletedSession;
  List<WalkingSession> get history =>
      List<WalkingSession>.unmodifiable(_history);
  bool get hasActiveSession =>
      _phase == SessionPhase.recording || _phase == SessionPhase.paused;

  Duration get activeDuration {
    if (_phase == SessionPhase.recording && _activeSegmentStartedAt != null) {
      return _completedActiveDuration +
          DateTime.now().difference(_activeSegmentStartedAt!);
    }
    return _completedActiveDuration;
  }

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
    _completedActiveDuration = Duration.zero;
    _startedAt = DateTime.now();
    _activeSegmentStartedAt = _startedAt;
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
      await _frameSubscription?.cancel();
      _frameSubscription = null;
      _phase = SessionPhase.idle;
      _errorMessage = 'Unable to start the session: $error';
      notifyListeners();
      return false;
    }
  }

  Future<void> pause() async {
    if (_phase != SessionPhase.recording || _activeSegmentStartedAt == null) {
      return;
    }
    _completedActiveDuration += DateTime.now().difference(
      _activeSegmentStartedAt!,
    );
    _activeSegmentStartedAt = null;
    await _sensorSource.pause();
    _phase = SessionPhase.paused;
    notifyListeners();
  }

  Future<void> resume() async {
    if (_phase != SessionPhase.paused) {
      return;
    }
    await _sensorSource.resume();
    _activeSegmentStartedAt = DateTime.now();
    _phase = SessionPhase.recording;
    notifyListeners();
  }

  Future<WalkingSession?> stop() async {
    if (_phase != SessionPhase.recording && _phase != SessionPhase.paused) {
      return null;
    }
    if (_phase == SessionPhase.recording && _activeSegmentStartedAt != null) {
      _completedActiveDuration += DateTime.now().difference(
        _activeSegmentStartedAt!,
      );
    }
    _activeSegmentStartedAt = null;
    _phase = SessionPhase.saving;
    notifyListeners();

    try {
      await _sensorSource.stop();
      await _frameSubscription?.cancel();
      _frameSubscription = null;
      final endedAt = DateTime.now();
      final startedAt = _startedAt ?? endedAt;
      final metrics = _analytics.calculate(
        frames: _frames,
        activeDuration: _completedActiveDuration,
      );
      final saved = await _repository.save(
        WalkingSession(
          id: null,
          startedAt: startedAt,
          endedAt: endedAt,
          activeDuration: _completedActiveDuration,
          isSimulated: true,
          frames: List<SensorFrame>.unmodifiable(_frames),
          metrics: metrics,
        ),
      );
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
    if (_phase != SessionPhase.recording) return;
    _currentFrame = frame;
    _frames.add(frame);
    notifyListeners();
  }

  @override
  void dispose() {
    _frameSubscription?.cancel();
    _sensorSource.dispose();
    super.dispose();
  }
}
