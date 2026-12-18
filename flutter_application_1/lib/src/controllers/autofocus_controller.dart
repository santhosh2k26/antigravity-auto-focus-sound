import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';

import '../models/app_settings.dart';
import '../models/monitor_status.dart';
import '../models/shortcut_config.dart';
import '../services/autostart_service.dart';
import '../services/platform_monitor_service.dart';
import '../services/settings_service.dart';
import '../services/tray_service.dart';
import '../services/update_service.dart';

/// Coordinates settings persistence, platform foreground monitoring,
/// tray/menu bar integration, and OS autostart.
class AutoFocusController extends ChangeNotifier {
  AutoFocusController({
    required this._monitorService,
    required this._settingsService,
    required this._autostartService,
    UpdateService? updateService,
    bool? isMacOSOverride,
  })  : _updateService = updateService ?? UpdateService(),
        isMacOS = isMacOSOverride ?? Platform.isMacOS {
    _status = _monitorService.currentStatus;
    _settings = AppSettings.defaults(isMacOS: isMacOS);
    _trayService = TrayService(
      onToggleAutoFocus: () => setAutoFocusEnabled(!_settings.autoFocusEnabled),
      onToggleMonitoring: () =>
          _status.isMonitoring ? stopMonitoring() : startMonitoring(),
      onQuitRequested: quitApp,
    );
  }

  final PlatformMonitorService _monitorService;
  final SettingsService _settingsService;
  final AutostartService _autostartService;
  final UpdateService _updateService;
  late final TrayService _trayService;
  final bool isMacOS;

  late AppSettings _settings;
  late MonitorStatus _status;
  UpdateInfo? _availableUpdate;
  StreamSubscription<MonitorStatus>? _statusSub;
  bool _initialized = false;

  AppSettings get settings => _settings;
  MonitorStatus get status => _status;
  UpdateInfo? get availableUpdate => _availableUpdate;
  String get currentVersion => UpdateService.currentVersion;
  bool get isInitialized => _initialized;
  bool get isTrayAvailable => _trayService.isInitialized;

  Future<void> initialize({bool enableTray = true}) async {
    if (_initialized) return;

    _settings = await _settingsService.load(isMacOSOverride: isMacOS);

    _statusSub = _monitorService.statusStream.listen((next) {
      _status = next;
      _syncTray();
      notifyListeners();
    });

    if (enableTray) {
      await _trayService.init(
        minimizeToTray: _settings.minimizeToTray,
        autoFocusEnabled: _settings.autoFocusEnabled,
        isMonitoring: _settings.monitoringEnabled,
      );
    }

    if (isMacOS) {
      await _monitorService.checkAccessibilityPermission();
    }

    if (_settings.monitoringEnabled) {
      await _monitorService.startMonitoring(_settings);
    }

    _initialized = true;
    notifyListeners();

    // Non-blocking background update check (no-op unless GITHUB_REPO is set).
    _checkForUpdatesQuietly();
  }

  Future<void> _checkForUpdatesQuietly() async {
    final update = await _updateService.checkForUpdate();
    if (update != null) {
      _availableUpdate = update;
      notifyListeners();
    }
  }

  Future<void> setAutoFocusEnabled(bool enabled) async {
    _settings = _settings.copyWith(autoFocusEnabled: enabled);
    await _settingsService.save(_settings);
    await _monitorService.updateSettings(_settings);
    await _syncTray();
    notifyListeners();
  }

  Future<void> startMonitoring() async {
    _settings = _settings.copyWith(monitoringEnabled: true);
    await _settingsService.save(_settings);
    await _monitorService.startMonitoring(_settings);
    await _syncTray();
    notifyListeners();
  }

  Future<void> stopMonitoring() async {
    _settings = _settings.copyWith(monitoringEnabled: false);
    await _settingsService.save(_settings);
    await _monitorService.stopMonitoring();
    await _syncTray();
    notifyListeners();
  }

  Future<void> setActivationDelayMs(int delayMs) async {
    _settings = _settings.copyWith(activationDelayMs: delayMs);
    await _settingsService.save(_settings);
    await _monitorService.updateSettings(_settings);
    notifyListeners();
  }

  Future<bool> setShortcut(ShortcutConfig shortcut) async {
    if (!shortcut.isSafe) return false;
    _settings = _settings.copyWith(shortcut: shortcut);
    await _settingsService.save(_settings);
    await _monitorService.updateSettings(_settings);
    notifyListeners();
    return true;
  }

  Future<void> setStartWithSystem(bool enabled) async {
    final ok = await _autostartService.setEnabled(enabled);
    _settings = _settings.copyWith(startWithSystem: ok ? enabled : false);
    await _settingsService.save(_settings);
    notifyListeners();
  }

  Future<void> setMinimizeToTray(bool enabled) async {
    _settings = _settings.copyWith(minimizeToTray: enabled);
    await _settingsService.save(_settings);
    await _syncTray();
    notifyListeners();
  }

  Future<void> setFocusOnCenterClick(bool enabled) async {
    _settings = _settings.copyWith(focusOnCenterClick: enabled);
    await _settingsService.save(_settings);
    await _monitorService.updateSettings(_settings);
    notifyListeners();
  }

  Future<void> setTypingSoundEnabled(bool enabled) async {
    _settings = _settings.copyWith(typingSoundEnabled: enabled);
    await _settingsService.save(_settings);
    await _monitorService.updateSettings(_settings);
    notifyListeners();
  }

  Future<void> setTypingSoundVolume(double volume) async {
    _settings = _settings.copyWith(typingSoundVolume: volume);
    await _settingsService.save(_settings);
    await _monitorService.updateSettings(_settings);
    notifyListeners();
  }

  Future<void> playTestTypingSound() async {
    await _monitorService.playTestTypingSound();
  }

  Future<void> refreshAccessibilityPermission() async {
    await _monitorService.checkAccessibilityPermission();
    notifyListeners();
  }

  Future<void> requestAccessibilityPermission() async {
    await _monitorService.requestAccessibilityPermission();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await _monitorService.checkAccessibilityPermission();
    notifyListeners();
  }

  Future<void> openAccessibilitySettings() async {
    await _monitorService.openAccessibilitySettings();
  }

  Future<void> _syncTray() async {
    await _trayService.updateState(
      minimizeToTray: _settings.minimizeToTray,
      autoFocusEnabled: _settings.autoFocusEnabled,
      isMonitoring: _status.isMonitoring,
    );
  }

  Future<void> quitApp() async {
    await _monitorService.stopMonitoring();
    _trayService.dispose();
    try {
      await windowManager.setPreventClose(false);
      await windowManager.close();
    } catch (_) {
      exit(0);
    }
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _trayService.dispose();
    _monitorService.dispose();
    super.dispose();
  }
}
