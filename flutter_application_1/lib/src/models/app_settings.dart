import 'dart:convert';

import 'shortcut_config.dart';

/// Persistent user configuration for Antigravity Auto-Focus.
class AppSettings {
  const AppSettings({
    required this.autoFocusEnabled,
    required this.monitoringEnabled,
    required this.activationDelayMs,
    required this.pollIntervalMs,
    required this.shortcut,
    required this.startWithSystem,
    required this.minimizeToTray,
    this.focusOnCenterClick = true,
    this.typingSoundEnabled = true,
    this.typingSoundVolume = 0.85,
  });

  final bool autoFocusEnabled;
  final bool monitoringEnabled;
  final int activationDelayMs;
  final int pollIntervalMs;
  final ShortcutConfig shortcut;
  final bool startWithSystem;
  final bool minimizeToTray;
  final bool focusOnCenterClick;
  final bool typingSoundEnabled;
  final double typingSoundVolume;

  factory AppSettings.defaults({required bool isMacOS}) {
    return AppSettings(
      autoFocusEnabled: true,
      monitoringEnabled: true,
      activationDelayMs: 5,
      pollIntervalMs: 80,
      shortcut: ShortcutConfig.antigravityDefault(isMacOS: isMacOS),
      startWithSystem: false,
      minimizeToTray: true,
      focusOnCenterClick: true,
      typingSoundEnabled: true,
      typingSoundVolume: 0.85,
    );
  }

  AppSettings copyWith({
    bool? autoFocusEnabled,
    bool? monitoringEnabled,
    int? activationDelayMs,
    int? pollIntervalMs,
    ShortcutConfig? shortcut,
    bool? startWithSystem,
    bool? minimizeToTray,
    bool? focusOnCenterClick,
    bool? typingSoundEnabled,
    double? typingSoundVolume,
  }) {
    return AppSettings(
      autoFocusEnabled: autoFocusEnabled ?? this.autoFocusEnabled,
      monitoringEnabled: monitoringEnabled ?? this.monitoringEnabled,
      activationDelayMs:
          (activationDelayMs ?? this.activationDelayMs).clamp(5, 1500),
      pollIntervalMs: (pollIntervalMs ?? this.pollIntervalMs).clamp(50, 1000),
      shortcut: shortcut ?? this.shortcut,
      startWithSystem: startWithSystem ?? this.startWithSystem,
      minimizeToTray: minimizeToTray ?? this.minimizeToTray,
      focusOnCenterClick: focusOnCenterClick ?? this.focusOnCenterClick,
      typingSoundEnabled: typingSoundEnabled ?? this.typingSoundEnabled,
      typingSoundVolume:
          (typingSoundVolume ?? this.typingSoundVolume).clamp(0.0, 1.0),
    );
  }

  Map<String, dynamic> toJson() => {
        'autoFocusEnabled': autoFocusEnabled,
        'monitoringEnabled': monitoringEnabled,
        'activationDelayMs': activationDelayMs,
        'pollIntervalMs': pollIntervalMs,
        'shortcut': shortcut.toJson(),
        'startWithSystem': startWithSystem,
        'minimizeToTray': minimizeToTray,
        'focusOnCenterClick': focusOnCenterClick,
        'typingSoundEnabled': typingSoundEnabled,
        'typingSoundVolume': typingSoundVolume,
      };

  factory AppSettings.fromJson(
    Map<String, dynamic> json, {
    required bool isMacOS,
  }) {
    final defaults = AppSettings.defaults(isMacOS: isMacOS);
    final shortcutJson = json['shortcut'];
    final parsedShortcut = shortcutJson is Map<String, dynamic>
        ? ShortcutConfig.fromJson(shortcutJson)
        : defaults.shortcut;

    return AppSettings(
      autoFocusEnabled:
          json['autoFocusEnabled'] as bool? ?? defaults.autoFocusEnabled,
      monitoringEnabled:
          json['monitoringEnabled'] as bool? ?? defaults.monitoringEnabled,
      activationDelayMs:
          (json['activationDelayMs'] as int? ?? defaults.activationDelayMs)
              .clamp(5, 1500),
      pollIntervalMs:
          (json['pollIntervalMs'] as int? ?? defaults.pollIntervalMs)
              .clamp(50, 1000),
      shortcut: parsedShortcut.isSafe ? parsedShortcut : defaults.shortcut,
      startWithSystem:
          json['startWithSystem'] as bool? ?? defaults.startWithSystem,
      minimizeToTray:
          json['minimizeToTray'] as bool? ?? defaults.minimizeToTray,
      focusOnCenterClick:
          json['focusOnCenterClick'] as bool? ?? defaults.focusOnCenterClick,
      typingSoundEnabled:
          json['typingSoundEnabled'] as bool? ?? defaults.typingSoundEnabled,
      typingSoundVolume:
          ((json['typingSoundVolume'] as num?)?.toDouble() ??
                  defaults.typingSoundVolume)
              .clamp(0.0, 1.0),
    );
  }

  String toJsonString() => jsonEncode(toJson());
}
