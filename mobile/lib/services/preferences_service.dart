import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

abstract class PreferencesStorage {
  Future<Map<String, dynamic>> load();
  Future<void> save(Map<String, dynamic> data);
}

class FilePreferencesStorage implements PreferencesStorage {
  FilePreferencesStorage({this.fileName = 'smartsol_settings.json'});

  final String fileName;
  File? _file;
  final Map<String, dynamic> _fallbackMemoryCache = <String, dynamic>{};

  Future<File?> _getFile() async {
    if (_file != null) return _file!;
    try {
      final dir = await getDatabasesPath();
      _file = File(path.join(dir, fileName));
      return _file!;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Map<String, dynamic>> load() async {
    try {
      final file = await _getFile();
      if (file == null) {
        return Map<String, dynamic>.from(_fallbackMemoryCache);
      }
      if (!await file.exists()) {
        return <String, dynamic>{};
      }
      final content = await file.readAsString();
      if (content.trim().isEmpty) return <String, dynamic>{};
      final decoded = jsonDecode(content);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return <String, dynamic>{};
    } catch (_) {
      return Map<String, dynamic>.from(_fallbackMemoryCache);
    }
  }

  @override
  Future<void> save(Map<String, dynamic> data) async {
    _fallbackMemoryCache
      ..clear()
      ..addAll(data);
    try {
      final file = await _getFile();
      if (file == null) return;
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(data), flush: true);
    } catch (_) {
      // Fallback cache preserves memory state
    }
  }
}

class InMemoryPreferencesStorage implements PreferencesStorage {
  InMemoryPreferencesStorage([Map<String, dynamic>? initial])
      : _data = Map<String, dynamic>.from(initial ?? <String, dynamic>{});

  final Map<String, dynamic> _data;

  @override
  Future<Map<String, dynamic>> load() async =>
      Map<String, dynamic>.from(_data);

  @override
  Future<void> save(Map<String, dynamic> data) async {
    _data
      ..clear()
      ..addAll(data);
  }
}
