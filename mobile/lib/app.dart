import 'package:flutter/material.dart';

import 'controllers/session_controller.dart';
import 'models/walking_session.dart';
import 'services/backend_client.dart';
import 'services/backend_gateway.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/insights_screen.dart';
import 'screens/live_session_screen.dart';
import 'screens/session_summary_screen.dart';

class SmartSolApp extends StatefulWidget {
  const SmartSolApp({super.key, required this.controller, this.backend});

  final SessionController controller;
  final BackendGateway? backend;

  @override
  State<SmartSolApp> createState() => _SmartSolAppState();
}

class _SmartSolAppState extends State<SmartSolApp> {
  late final BackendGateway _backend;

  @override
  void initState() {
    super.initState();
    _backend = widget.backend ?? BackendClient();
    widget.controller.initialize();
  }

  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF126A6B);
    return MaterialApp(
      title: 'SmartSol',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          brightness: Brightness.light,
          primary: primary,
        ),
        scaffoldBackgroundColor: const Color(0xFFF7FAFB),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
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
          );
        },
      ),
    );
  }
}

class SmartSolShell extends StatefulWidget {
  const SmartSolShell({
    super.key,
    required this.controller,
    required this.backend,
  });

  final SessionController controller;
  final BackendGateway backend;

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
      final started = await widget.controller.start();
      if (!started || !mounted) return;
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

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      HomeScreen(
        controller: widget.controller,
        onOpenLiveSession: _openLiveSession,
        onOpenSession: _openSession,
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
