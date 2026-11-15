import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartsol_mobile/controllers/session_controller.dart';
import 'package:smartsol_mobile/controllers/theme_controller.dart';
import 'package:smartsol_mobile/repositories/session_repository.dart';
import 'package:smartsol_mobile/screens/settings_screen.dart';
import 'package:smartsol_mobile/services/backend_gateway.dart';
import 'package:smartsol_mobile/services/in_memory_session_storage.dart';
import 'package:smartsol_mobile/services/preferences_service.dart';
import 'package:smartsol_mobile/services/simulated_sensor_data_source.dart';
import 'package:smartsol_mobile/theme/app_theme.dart';
import 'package:smartsol_mobile/widgets/demo_banner.dart';
import 'package:smartsol_mobile/widgets/foot_pressure_map.dart';

import 'support/session_fixture.dart';

void main() {
  group('ThemeController', () {
    test('initializes with system theme by default', () async {
      final storage = InMemoryPreferencesStorage();
      final controller = ThemeController(storage: storage);
      await controller.initialize();

      expect(controller.themeMode, ThemeMode.system);
      expect(controller.isLoaded, isTrue);
    });

    test('loads saved theme preference from storage', () async {
      final storage = InMemoryPreferencesStorage({'theme_mode': 'dark'});
      final controller = ThemeController(storage: storage);
      await controller.initialize();

      expect(controller.themeMode, ThemeMode.dark);
    });

    test('saves updated theme preference', () async {
      final storage = InMemoryPreferencesStorage();
      final controller = ThemeController(storage: storage);
      await controller.initialize();

      await controller.setThemeMode(ThemeMode.light);
      expect(controller.themeMode, ThemeMode.light);

      final saved = await storage.load();
      expect(saved['theme_mode'], 'light');

      await controller.setThemeMode(ThemeMode.dark);
      expect(controller.themeMode, ThemeMode.dark);
      final savedDark = await storage.load();
      expect(savedDark['theme_mode'], 'dark');
    });
  });

  group('AppTheme Tokens & Extensions', () {
    test('light theme has expected medical-tech palette and semantics', () {
      final theme = AppTheme.lightTheme;
      expect(theme.brightness, Brightness.light);
      expect(theme.colorScheme.primary, AppTheme.primaryDeepTeal);
      expect(theme.scaffoldBackgroundColor, AppTheme.lightBg);

      final semantics = theme.extension<AppSemanticColors>();
      expect(semantics, isNotNull);
      expect(semantics!.footSilhouetteFill, const Color(0xFFE4EAF0));
      expect(semantics.warningBackground, const Color(0xFFFFF7E6));
    });

    test('dark theme has expected medical-tech palette and semantics', () {
      final theme = AppTheme.darkTheme;
      expect(theme.brightness, Brightness.dark);
      expect(theme.colorScheme.primary, AppTheme.accentMintDark);
      expect(theme.scaffoldBackgroundColor, AppTheme.darkBg);

      final semantics = theme.extension<AppSemanticColors>();
      expect(semantics, isNotNull);
      expect(semantics!.footSilhouetteFill, const Color(0xFF1B2733));
      expect(semantics.warningBackground, const Color(0xFF2A2012));
    });
  });

  group('Widget Theme Rendering', () {
    testWidgets('renders DemoBanner with semantic colors in light theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(body: DemoBanner()),
        ),
      );
      await tester.pump();

      expect(find.byType(DemoBanner), findsOneWidget);
      expect(
        find.text('DEMO / SIMULATED DATA — NOT REAL SENSOR MEASUREMENTS'),
        findsOneWidget,
      );
    });

    testWidgets('renders DemoBanner with semantic colors in dark theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: DemoBanner()),
        ),
      );
      await tester.pump();

      expect(find.byType(DemoBanner), findsOneWidget);
      expect(
        find.text('DEMO / SIMULATED DATA — NOT REAL SENSOR MEASUREMENTS'),
        findsOneWidget,
      );
    });

    testWidgets('renders FootPressureMap in dark theme without crash', (
      tester,
    ) async {
      final session = simulatedSession();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: FootPressureMap(frame: session.frames.first),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(FootPressureMap), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SettingsScreen switches theme mode', (tester) async {
      final storage = InMemoryPreferencesStorage();
      final themeCtrl = ThemeController(storage: storage);
      await themeCtrl.initialize();

      final sessionCtrl = SessionController(
        repository: SessionRepository(InMemorySessionStorage()),
        sensorSource: SimulatedSensorDataSource(),
      );
      await sessionCtrl.initialize();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeCtrl.themeMode,
          home: SettingsScreen(
            themeController: themeCtrl,
            sessionController: sessionCtrl,
            backend: _NoopGateway(),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);

      await tester.tap(find.text('Dark'));
      await tester.pump();

      expect(themeCtrl.themeMode, ThemeMode.dark);
      final saved = await storage.load();
      expect(saved['theme_mode'], 'dark');

      sessionCtrl.dispose();
    });
  });
}

class _NoopGateway extends Fake implements BackendGateway {}
