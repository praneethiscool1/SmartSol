import 'package:flutter/material.dart';

import 'controllers/session_controller.dart';
import 'controllers/theme_controller.dart';
import 'models/walking_session.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/insights_screen.dart';
import 'screens/live_session_screen.dart';
import 'screens/session_summary_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/recording_setup_screen.dart';
import 'services/backend_client.dart';
import 'services/backend_gateway.dart';
import 'theme/app_theme.dart';

class SmartSolApp extends StatefulWidget {
  const SmartSolApp({
    super.key,
    required this.controller,
    this.backend,
    this.themeController,
  });

  final SessionController controller;
  final BackendGateway? backend;
  final ThemeController? themeController;

  @override
  State<SmartSolApp> createState() => _SmartSolAppState();
}

class _SmartSolAppState extends State<SmartSolApp> with WidgetsBindingObserver {
  late final BackendGateway _backend;
  late final ThemeController _themeController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _backend = widget.backend ?? BackendClient();
    _themeController = widget.themeController ?? ThemeController();
    _themeController.initialize();
    widget.controller.initialize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden) &&
        widget.controller.phase == SessionPhase.recording) {
      widget.controller.pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.themeController == null) {
      _themeController.dispose();
    }
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _themeController,
      builder: (context, _) {
        return MaterialApp(
          title: 'SmartSol',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: _themeController.themeMode,
          home: AnimatedBuilder(
            animation: widget.controller,
            builder: (context, child) {
              if (widget.controller.isLoading) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              return SmartSolShell(
                controller: widget.controller,
                backend: _backend,
                themeController: _themeController,
              );
            },
          ),
        );
      },
    );
  }
}

class SmartSolShell extends StatefulWidget {
  const SmartSolShell({
    super.key,
    required this.controller,
    required this.backend,
    required this.themeController,
  });

  final SessionController controller;
  final BackendGateway backend;
  final ThemeController themeController;

  @override
  State<SmartSolShell> createState() => _SmartSolShellState();
}

class _SmartSolShellState extends State<SmartSolShell> {
  var _selectedIndex = 0;

  String get _title => <String>[
    'SmartSol',
    'Session history',
    'SmartSol Insights',
  ][_selectedIndex];

  Future<void> _openLiveSession() async {
    if (!widget.controller.hasActiveSession) {
      final started = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => RecordingSetupScreen(controller: widget.controller),
        ),
      );
      if (started != true || !mounted) return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => LiveSessionScreen(
          controller: widget.controller,
          backend: widget.backend,
        ),
      ),
    );
  }

  Future<void> _openSession(WalkingSession summary) async {
    final id = summary.id;
    final session = id == null
        ? summary
        : await widget.controller.loadSession(id) ?? summary;
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => SessionSummaryScreen(
          controller: widget.controller,
          session: session,
          backend: widget.backend,
        ),
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => SettingsScreen(
          themeController: widget.themeController,
          sessionController: widget.controller,
          backend: widget.backend,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeScreen(
        controller: widget.controller,
        onOpenLiveSession: _openLiveSession,
        onOpenSession: _openSession,
        onNavigateToTab: (index) => setState(() => _selectedIndex = index),
      ),
      HistoryScreen(controller: widget.controller, onOpenSession: _openSession),
      InsightsScreen(controller: widget.controller),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _title,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: false,
        actions: <Widget>[
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: _openSettings,
          ),
        ],
      ),
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'History',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'Insights',
          ),
        ],
      ),
    );
  }
}
