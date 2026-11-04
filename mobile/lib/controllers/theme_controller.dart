import 'package:flutter/material.dart';

import '../services/preferences_service.dart';

class ThemeController extends ChangeNotifier {
  ThemeController({PreferencesStorage? storage})
      : _storage = storage ?? FilePreferencesStorage();

  final PreferencesStorage _storage;
  ThemeMode _themeMode = ThemeMode.system;
  bool _isLoaded = false;

  static const _themePrefKey = 'theme_mode';

  ThemeMode get themeMode => _themeMode;
  bool get isLoaded => _isLoaded;

  Future<void> initialize() async {
    try {
      final prefs = await _storage.load();
      final modeString = prefs[_themePrefKey] as String?;
      if (modeString != null) {
        _themeMode = switch (modeString) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        };
      }
    } catch (_) {
      _themeMode = ThemeMode.system;
    } finally {
      _isLoaded = true;
      notifyListeners();
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();

    final modeString = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _storage.save(<String, dynamic>{_themePrefKey: modeString});
  }
}
