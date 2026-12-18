import 'dart:async';

import 'package:flutter/services.dart';

import '../models/app_settings.dart';
import '../models/monitor_status.dart';
import '../models/shortcut_config.dart';
import 'app_matcher.dart';
import 'platform_monitor_service.dart';

/// macOS implementation communicating with `FocusMonitorPlugin.swift` over
/// MethodChannel + EventChannel (`NSWorkspace` + `CGEvent` + `AXIsProcessTrusted`).
class MacOSMonitorService implements PlatformMonitorService {
  static const _methodChannel = MethodChannel('com.antigravity.autofocus/monitor');
  static const _eventChannel = EventChannel('com.antigravity.autofocus/events');

  final _statusController = StreamController<MonitorStatus>.broadcast();
  MonitorStatus _status = MonitorStatus.initial(platformName: 'macOS');
  StreamSubscription<dynamic>? _eventSub;
  bool _disposed = false;

  @override
  Stream<MonitorStatus> get statusStream => _statusController.stream;

  @override
  MonitorStatus get currentStatus => _status;

  @override
  Future<void> startMonitoring(AppSettings settings) async {
    _ensureEventSubscription();
    try {
      final hasPermission = await checkAccessibilityPermission();
      await _methodChannel.invokeMethod<void>('startMonitoring', {
        'autoFocusEnabled': settings.autoFocusEnabled,
        'activationDelayMs': settings.activationDelayMs,
        'focusOnCenterClick': settings.focusOnCenterClick,
        'typingSoundEnabled': settings.typingSoundEnabled,
        'typingSoundVolume': settings.typingSoundVolume,
        'shortcut': _shortcutPayload(settings.shortcut),
      });
      _emitStatus(
        _status.copyWith(
          isMonitoring: true,
          hasAccessibilityPermission: hasPermission,
          clearError: true,
        ),
      );
    } on PlatformException catch (e) {
      _emitStatus(
        _status.copyWith(
          isMonitoring: false,
          lastError: e.message ?? 'Failed to start macOS monitor.',
        ),
      );
    }
  }

  @override
  Future<void> stopMonitoring() async {
    try {
      await _methodChannel.invokeMethod<void>('stopMonitoring');
    } catch (_) {}
    _emitStatus(
      _status.copyWith(
        isMonitoring: false,
        isAntigravityActive: false,
        activeAppName: 'Stopped',
      ),
    );
  }

  @override
  Future<void> updateSettings(AppSettings settings) async {
    try {
      await _methodChannel.invokeMethod<void>('updateSettings', {
        'autoFocusEnabled': settings.autoFocusEnabled,
        'activationDelayMs': settings.activationDelayMs,
        'focusOnCenterClick': settings.focusOnCenterClick,
        'typingSoundEnabled': settings.typingSoundEnabled,
        'typingSoundVolume': settings.typingSoundVolume,
        'shortcut': _shortcutPayload(settings.shortcut),
      });
    } on PlatformException catch (e) {
      _emitStatus(_status.copyWith(lastError: e.message));
    }
  }

  @override
  Future<bool> checkAccessibilityPermission() async {
    try {
      final granted =
          await _methodChannel.invokeMethod<bool>('checkAccessibilityPermission');
      final isGranted = granted ?? false;
      _emitStatus(_status.copyWith(hasAccessibilityPermission: isGranted));
      return isGranted;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> requestAccessibilityPermission() async {
    try {
      await _methodChannel.invokeMethod<void>('requestAccessibilityPermission');
    } catch (e) {
      _emitStatus(_status.copyWith(lastError: 'Permission request failed: $e'));
    }
  }

  @override
  Future<void> openAccessibilitySettings() async {
    try {
      await _methodChannel.invokeMethod<void>('openAccessibilitySettings');
    } catch (e) {
      _emitStatus(
        _status.copyWith(lastError: 'Could not open System Settings: $e'),
      );
    }
  }

  @override
  Future<bool> triggerFocusIfActive(ShortcutConfig shortcut) async {
    try {
      final ok = await _methodChannel.invokeMethod<bool>(
        'triggerFocusIfActive',
        {'shortcut': _shortcutPayload(shortcut)},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> playTestTypingSound() async {
    try {
      await _methodChannel.invokeMethod<void>('playTestTypingSound');
    } catch (_) {}
  }

  void _ensureEventSubscription() {
    if (_eventSub != null) return;
    _eventSub = _eventChannel.receiveBroadcastStream().listen(
      _handleNativeEvent,
      onError: (Object err) {
        _emitStatus(_status.copyWith(lastError: err.toString()));
      },
    );
  }

  void _handleNativeEvent(dynamic raw) {
    if (raw is! Map) return;
    final event = Map<String, dynamic>.from(raw);
    final type = event['type'] as String? ?? '';

    if (type == 'appChanged') {
      final bundleId = event['bundleIdentifier'] as String? ?? '';
      final appName = event['localizedName'] as String? ?? 'Unknown';
      final isAntigravity = AntigravityAppMatcher.isMacOSAntigravity(
        bundleIdentifier: bundleId,
        localizedName: appName,
      );
      _emitStatus(
        _status.copyWith(
          isAntigravityActive: isAntigravity,
          activeAppName: appName,
          activeProcessName: bundleId,
          activeWindowTitle: appName,
          clearError: true,
        ),
      );
    } else if (type == 'focusTriggered') {
      _emitStatus(
        _status.copyWith(
          lastFocusTriggeredAt: DateTime.now(),
          triggerCount: _status.triggerCount + 1,
          clearError: true,
        ),
      );
    } else if (type == 'permissionChanged') {
      final granted = event['granted'] as bool? ?? false;
      _emitStatus(_status.copyWith(hasAccessibilityPermission: granted));
    } else if (type == 'error') {
      _emitStatus(_status.copyWith(lastError: event['message'] as String?));
    }
  }

  Map<String, dynamic> _shortcutPayload(ShortcutConfig shortcut) => {
        'keyCode': shortcut.macOSKeyCode ?? 0x25, // 0x25 = 'L'
        'ctrl': shortcut.ctrl,
        'meta': shortcut.meta,
        'alt': shortcut.alt,
        'shift': shortcut.shift,
        'isSafe': shortcut.isSafe,
      };

  void _emitStatus(MonitorStatus next) {
    _status = next;
    if (!_disposed && !_statusController.isClosed) {
      _statusController.add(_status);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _eventSub?.cancel();
    _statusController.close();
  }
}
