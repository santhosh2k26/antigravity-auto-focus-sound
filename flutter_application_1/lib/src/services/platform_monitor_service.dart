import 'dart:io';

import '../models/app_settings.dart';
import '../models/monitor_status.dart';
import '../models/shortcut_config.dart';
import 'macos_monitor_service.dart';
import 'windows_monitor_service.dart';

/// Platform-agnostic contract for monitoring foreground applications and
/// focusing the Antigravity chat input when Antigravity becomes active.
abstract class PlatformMonitorService {
  Stream<MonitorStatus> get statusStream;
  MonitorStatus get currentStatus;

  Future<void> startMonitoring(AppSettings settings);
  Future<void> stopMonitoring();
  Future<void> updateSettings(AppSettings settings);

  /// Returns `true` if the OS grants permission to monitor/send input.
  Future<bool> checkAccessibilityPermission();

  /// Prompts the user for Accessibility permission (macOS only).
  Future<void> requestAccessibilityPermission();

  /// Opens the OS Accessibility settings pane (macOS only).
  Future<void> openAccessibilitySettings();

  /// Triggers the focus shortcut immediately if Antigravity is currently active.
  Future<bool> triggerFocusIfActive(ShortcutConfig shortcut);

  /// Plays a single typing sound preview at the current volume.
  Future<void> playTestTypingSound();

  void dispose();
}

class UnsupportedMonitorService implements PlatformMonitorService {
  final _status = MonitorStatus.initial(platformName: Platform.operatingSystem);

  @override
  Stream<MonitorStatus> get statusStream => const Stream.empty();

  @override
  MonitorStatus get currentStatus => _status;

  @override
  Future<bool> checkAccessibilityPermission() async => false;

  @override
  Future<void> openAccessibilitySettings() async {}

  @override
  Future<void> requestAccessibilityPermission() async {}

  @override
  Future<void> startMonitoring(AppSettings settings) async {}

  @override
  Future<void> stopMonitoring() async {}

  @override
  Future<bool> triggerFocusIfActive(ShortcutConfig shortcut) async => false;

  @override
  Future<void> playTestTypingSound() async {}

  @override
  Future<void> updateSettings(AppSettings settings) async {}

  @override
  void dispose() {}
}

PlatformMonitorService createPlatformMonitorService() {
  if (Platform.isWindows) {
    return WindowsMonitorService();
  }
  if (Platform.isMacOS) {
    return MacOSMonitorService();
  }
  return UnsupportedMonitorService();
}
