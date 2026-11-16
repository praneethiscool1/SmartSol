import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';
import 'package:smartsol_mobile/screens/recording_setup_screen.dart';
import 'package:smartsol_mobile/screens/readiness_screen.dart';
import 'package:smartsol_mobile/widgets/cycle_overlay_card.dart';
import 'package:smartsol_mobile/theme/app_theme.dart';

import 'support/session_fixture.dart';

ThemeData previewTheme(bool dark) {
  final theme = dark ? AppTheme.darkTheme : AppTheme.lightTheme;
  if (Platform.environment['SMARTSOL_FONT_DIR'] == null) return theme;
  return theme.copyWith(
    textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
    primaryTextTheme: theme.primaryTextTheme.apply(fontFamily: 'Roboto'),
  );
}

void main() {
  setUpAll(() async {
    final dir = Platform.environment['SMARTSOL_FONT_DIR'];
    if (dir == null) return;
    final regular = FontLoader('Roboto')
      ..addFont(
        File('$dir/roboto-regular.ttf')
            .readAsBytes()
            .then(ByteData.sublistView),
      );
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        File('$dir/materialicons-regular.otf')
            .readAsBytes()
            .then(ByteData.sublistView),
      );
    final fallback = FontLoader('Ahem')
      ..addFont(
        File('$dir/roboto-regular.ttf')
            .readAsBytes()
            .then(ByteData.sublistView),
      );
    await fallback.load();
    await regular.load();
    await icons.load();
  });
  testWidgets('pre-hardware screens render with app themes and large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = SessionController(
      repository: SessionRepository(InMemorySessionStorage()),
      sensorSource: SimulatedSensorDataSource(),
    );
    await controller.initialize();
    addTearDown(controller.dispose);
    final session = simulatedSession();
    final pages = <String, Widget>{
      'setup_light': RecordingSetupScreen(controller: controller),
      'setup_dark': RecordingSetupScreen(controller: controller),
      'readiness_light': const ReadinessScreen(),
      'cycle_overlay_dark': Scaffold(
        appBar: AppBar(title: const Text('Gait explorer')),
        body: SingleChildScrollView(
          child: CycleOverlayCard(
            frames: session.frames,
            cycles: session.metrics.gaitAnalysis.cycles,
          ),
        ),
      ),
    };
    for (final page in pages.entries) {
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: previewTheme(page.key.endsWith('dark')),
          home: RepaintBoundary(key: key, child: page.value),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final output = Platform.environment['SMARTSOL_PREVIEW_DIR'];
      if (output != null) {
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          await Directory(output).create(recursive: true);
          await File('$output/${page.key}.png')
              .writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(1.5),
          ),
          child: RecordingSetupScreen(controller: controller),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
