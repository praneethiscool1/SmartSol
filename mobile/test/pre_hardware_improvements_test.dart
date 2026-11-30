import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/models/zone_pressure_calibration.dart';
import 'package:smartsol_mobile/screens/readiness_screen.dart';
import 'package:smartsol_mobile/services/demo_sensor_data_source.dart';
import 'package:smartsol_mobile/utils/pressure_units.dart';

void main() {
  test('physical index never uses demo kPa formatting', () {
    expect(formatSessionPressure(70, isSimulated: true), '280 kPa');
    expect(formatSessionPressure(70, isSimulated: false), '70/100 load index');
  });

  test('the examples are repeatable, distinct and unsaved', () async {
    final first = await buildExampleSession();
    final repeated = await buildExampleSession();
    final alternate = await buildExampleSession(alternate: true);
    expect(first.id, isNull);
    expect(first.isSimulated, isTrue);
    expect(first.frames.length, 1200);
    expect(first.frames[24].loads, repeated.frames[24].loads);
    expect(first.metrics.meanLoad, repeated.metrics.meanLoad);
    expect(first.metrics.meanLoad, isNot(alternate.metrics.meanLoad));
    expect(first.context['scenario'], exampleScenarioKey);
    expect(alternate.id, isNull);
  });

  test(
    'calibration interpolates inverse ADC polarity without extrapolation',
    () {
      ZonePressureCalibration profile(List<PressureReference> points) =>
          ZonePressureCalibration(
            profileId: 'fixture-v1',
            zone: 'heel_medial',
            calibratedAt: DateTime.utc(2000),
            referenceMethod: 'controlled reference load',
            references: points,
          );
      final calibration = profile([(adc: 100, kPa: 120), (adc: 300, kPa: 0)]);
      expect(calibration.pressureFor(100), 120);
      expect(calibration.pressureFor(200), 60);
      expect(calibration.pressureFor(300), 0);
      expect(calibration.pressureFor(99), isNull);
      expect(calibration.pressureFor(301), isNull);
      expect(
        () => profile([(adc: 100, kPa: 0), (adc: 100, kPa: 20)]),
        throwsArgumentError,
      );
    },
  );

  testWidgets('insole check reports missing and rejected packets and flags', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: ReadinessScreen()));
    final run = find.text('Run local packet check');
    await tester.scrollUntilVisible(run, 300);
    await tester.ensureVisible(run);
    await tester.pumpAndSettle();
    await tester.tap(run);
    await tester.pumpAndSettle();
    expect(find.text('3 accepted, 1 missing, 2 rejected'), findsOneWidget);
    final flag = find.text('Near ADC rail');
    await tester.scrollUntilVisible(
      flag,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(flag, findsOneWidget);
    expect(find.text('Heel (outer side)'), findsOneWidget);
    final field = find.byType(TextField);
    await tester.scrollUntilVisible(
      field,
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(field, '0,0,9,8,7,6,5,4,3,2,0,0');
    final check = find.text('Check pasted capture');
    await tester.ensureVisible(check);
    await tester.pumpAndSettle();
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(find.text('1 accepted, 0 missing, 0 rejected'), findsOneWidget);
    expect(find.text('Pasted capture'), findsOneWidget);
  });
}
