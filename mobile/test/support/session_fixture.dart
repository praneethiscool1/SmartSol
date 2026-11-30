import 'package:smartsol_mobile/models/sensor_frame.dart';
import 'package:smartsol_mobile/models/walking_session.dart';
import 'package:smartsol_mobile/services/analytics_service.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';

WalkingSession simulatedSession({
  int frameCount = 85,
  int daysAgo = 0,
  Map<String, String> context = const {},
}) {
  final source = SimulatedSensorDataSource();
  final startedAt = DateTime(2026, 11, 1, 10).subtract(Duration(days: daysAgo));
  final frames = List<SensorFrame>.generate(frameCount, (index) {
    final sample = source.frameAt(
      Duration(milliseconds: index * 100),
      sequence: index,
    );
    return SensorFrame(
      timestamp: startedAt.add(Duration(milliseconds: index * 100)),
      sequence: index,
      loads: sample.loads,
    );
  });
  return WalkingSession(
    id: 1,
    startedAt: startedAt,
    endedAt: startedAt.add(Duration(milliseconds: frameCount * 100)),
    activeDuration: Duration(milliseconds: frameCount * 100),
    isSimulated: true,
    context: context,
    frames: frames,
    metrics: const AnalyticsService().calculate(
      frames: frames,
      activeDuration: Duration(milliseconds: frameCount * 100),
    ),
  );
}
