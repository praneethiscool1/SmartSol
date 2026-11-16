import 'package:flutter/material.dart';

import '../controllers/session_controller.dart';
import '../controllers/theme_controller.dart';
import '../models/backend_models.dart';
import '../services/backend_gateway.dart';
import '../theme/app_theme.dart';
import 'readiness_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.themeController,
    required this.sessionController,
    required this.backend,
  });

  final ThemeController themeController;
  final SessionController sessionController;
  final BackendGateway backend;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _checkingBackend = false;
  BackendHealth? _backendHealth;
  BackendGeminiStatus? _geminiStatus;
  String? _backendError;

  @override
  void initState() {
    super.initState();
    _checkBackendStatus();
  }

  Future<void> _checkBackendStatus() async {
    setState(() {
      _checkingBackend = true;
      _backendError = null;
    });
    try {
      final results = await Future.wait<Object>([
        widget.backend.checkHealth(),
        widget.backend.fetchGeminiStatus(),
      ]);
      if (!mounted) return;
      setState(() {
        _backendHealth = results[0] as BackendHealth;
        _geminiStatus = results[1] as BackendGeminiStatus;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _backendError = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() => _checkingBackend = false);
      }
    }
  }

  Future<void> _confirmClearStorage() async {
    final count = widget.sessionController.history.length;
    final totalFrames = widget.sessionController.history.fold<int>(
      0,
      (sum, s) => sum + s.metrics.sampleCount,
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all session data?'),
        content: Text(
          'This will permanently delete $count saved sessions ($totalFrames recorded sensor frames) from local SQLite storage. This action cannot be undone.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await widget.sessionController.clearAllSessions();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All local sessions have been cleared.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final semantic = context.semanticColors;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings & Device Status')),
      body: AnimatedBuilder(
        animation: Listenable.merge([
          widget.themeController,
          widget.sessionController,
        ]),
        builder: (context, _) {
          final history = widget.sessionController.history;
          final sessionCount = history.length;
          final frameCount = history.fold<int>(
            0,
            (sum, s) => sum + s.metrics.sampleCount,
          );
          // Estimated database size: ~180 bytes per frame + session summary overhead
          final estimatedBytes = (frameCount * 180) + (sessionCount * 1024);
          final estimatedKb = (estimatedBytes / 1024).toStringAsFixed(1);

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
            children: <Widget>[
              // SECTION 1: APPEARANCE
              _SectionHeader(icon: Icons.palette_outlined, title: 'Appearance'),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Theme preference',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Light, Dark, or follow your system appearance.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          segments: const <ButtonSegment<ThemeMode>>[
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.system,
                              icon: Icon(Icons.brightness_auto, size: 18),
                              label: Text('System'),
                            ),
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.light,
                              icon: Icon(Icons.light_mode, size: 18),
                              label: Text('Light'),
                            ),
                            ButtonSegment<ThemeMode>(
                              value: ThemeMode.dark,
                              icon: Icon(Icons.dark_mode, size: 18),
                              label: Text('Dark'),
                            ),
                          ],
                          selected: <ThemeMode>{
                            widget.themeController.themeMode,
                          },
                          onSelectionChanged: (newSelection) {
                            widget.themeController.setThemeMode(
                              newSelection.first,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // SECTION 2: SENSOR & HARDWARE CONFIGURATION
              _SectionHeader(
                icon: Icons.sensors_outlined,
                title: 'Sensor & Hardware Configuration',
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: semantic.successColor.withValues(
                                alpha: 0.15,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.check_circle_outline,
                              color: semantic.successColor,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Active input: Simulated insole',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '8-zone Velostat waveform • 50 Hz target (20 ms sample interval, 33 ms UI throttle)',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.bluetooth_disabled,
                              color: colorScheme.onSurfaceVariant,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'ESP32-S3 BLE Hardware',
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Hardware not connected (Pending Phase 7)',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Offline',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Physical BLE firmware connection is not active in this development phase. SmartSol runs completely in standalone simulated mode with zero hardware dependency.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // SECTION 3: BACKEND & AI SERVICES
              _SectionHeader(
                icon: Icons.cloud_outlined,
                title: 'Backend & AI Services',
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            _backendHealth != null
                                ? Icons.cloud_done_outlined
                                : (_backendError != null
                                      ? Icons.cloud_off_outlined
                                      : Icons.cloud_sync_outlined),
                            color: _backendHealth != null
                                ? semantic.successColor
                                : (_backendError != null
                                      ? colorScheme.error
                                      : colorScheme.primary),
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  _backendHealth != null
                                      ? 'FastAPI backend connected'
                                      : (_backendError != null
                                            ? 'Backend offline'
                                            : 'Checking backend...'),
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  _backendHealth != null
                                      ? 'Service: ${_backendHealth!.service} (${_backendHealth!.mode})'
                                      : (_backendError != null
                                            ? 'Local server at 127.0.0.1:8000 unreachable'
                                            : 'Probing connection'),
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_checkingBackend)
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else
                            IconButton(
                              icon: const Icon(Icons.refresh, size: 20),
                              tooltip: 'Refresh status',
                              onPressed: _checkBackendStatus,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 12),
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.auto_awesome,
                            color: _geminiStatus?.configured == true
                                ? semantic.successColor
                                : colorScheme.onSurfaceVariant,
                            size: 18,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Google Gemini AI',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  _geminiStatus != null
                                      ? (_geminiStatus!.configured
                                            ? 'Configured (${_geminiStatus!.model})'
                                            : 'Not configured on backend')
                                      : 'Status pending',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'API keys remain confidential on the backend server environment and are never requested, stored, or revealed in the mobile client.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // SECTION 4: STORAGE & DATA MANAGEMENT
              _SectionHeader(
                icon: Icons.storage_outlined,
                title: 'Storage & Data Management',
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _StorageMetric(
                              label: 'Sessions',
                              value: '$sessionCount',
                              icon: Icons.list_alt,
                            ),
                          ),
                          Expanded(
                            child: _StorageMetric(
                              label: 'Stored frames',
                              value: '$frameCount',
                              icon: Icons.data_array,
                            ),
                          ),
                          Expanded(
                            child: _StorageMetric(
                              label: 'Est. size',
                              value: '$estimatedKb KB',
                              icon: Icons.sd_storage_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Data is stored locally in SQLite on your device. Clearing data deletes all session summaries and raw sensor frames.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: colorScheme.error,
                            side: BorderSide(
                              color: colorScheme.error.withValues(alpha: 0.5),
                            ),
                          ),
                          onPressed: sessionCount > 0
                              ? _confirmClearStorage
                              : null,
                          icon: const Icon(
                            Icons.delete_sweep_outlined,
                            size: 20,
                          ),
                          label: const Text('Clear all session data'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // SECTION 4b: DEMO AND TECHNICAL TOOLS
              _SectionHeader(
                icon: Icons.science_outlined,
                title: 'Demo and technical tools',
              ),
              const SizedBox(height: 10),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.science_outlined),
                  title: const Text('Readiness and demo lab'),
                  subtitle: const Text(
                    'Packet checks, fault simulation and decoder tests for the teacher demo and hardware preparation. Not needed for normal walking recordings.',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ReadinessScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // SECTION 5: CLINICAL & REGULATORY NOTICE
              _SectionHeader(
                icon: Icons.medical_information_outlined,
                title: 'Clinical & Regulatory Notice',
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'SmartSol is an experimental engineering platform. Simulated pressure readings are shown in approximate kPa (demo scale: 100 index points = 400 kPa) and are not calibrated physical sensor measurements. The application is intended solely for research, demonstration, and algorithm development and does not diagnose, treat, or prevent any medical condition.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: <Widget>[
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }
}

class _StorageMetric extends StatelessWidget {
  const _StorageMetric({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(icon, size: 14, color: theme.colorScheme.primary),
            const SizedBox(width: 4),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
