import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';

/// Persists [AppSettings] locally using SharedPreferences.
class SettingsService {
  static const _settingsKey = 'antigravity_autofocus_settings_v1';

  Future<AppSettings> load({bool? isMacOSOverride}) async {
    final isMacOS = isMacOSOverride ?? Platform.isMacOS;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_settingsKey);
      if (raw == null || raw.isEmpty) {
        return AppSettings.defaults(isMacOS: isMacOS);
      }
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppSettings.fromJson(decoded, isMacOS: isMacOS);
      }
    } catch (_) {}
    return AppSettings.defaults(isMacOS: isMacOS);
  }

  Future<void> save(AppSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_settingsKey, settings.toJsonString());
    } catch (_) {}
  }
}
