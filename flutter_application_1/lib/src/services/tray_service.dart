import 'dart:io';

import 'package:flutter/material.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

/// Manages the system tray (Windows) / menu bar (macOS) icon and window
/// minimize-to-tray behavior.
class TrayService with TrayListener, WindowListener {
  TrayService({
    required this.onToggleAutoFocus,
    required this.onToggleMonitoring,
    required this.onQuitRequested,
  });

  final VoidCallback onToggleAutoFocus;
  final VoidCallback onToggleMonitoring;
  final Future<void> Function() onQuitRequested;

  bool _initialized = false;
  bool _minimizeToTray = true;
  bool _autoFocusEnabled = true;
  bool _isMonitoring = true;

  bool get isInitialized => _initialized;

  Future<void> init({
    required bool minimizeToTray,
    required bool autoFocusEnabled,
    required bool isMonitoring,
  }) async {
    if (_initialized) return;
    if (!Platform.isWindows && !Platform.isMacOS) return;

    _minimizeToTray = minimizeToTray;
    _autoFocusEnabled = autoFocusEnabled;
    _isMonitoring = isMonitoring;

    try {
      await windowManager.ensureInitialized();
      windowManager.addListener(this);
      await windowManager.setPreventClose(minimizeToTray);

      trayManager.addListener(this);
      final iconPath = Platform.isWindows
          ? 'assets/tray_icon.ico'
          : 'assets/tray_icon.png';
      await trayManager.setIcon(iconPath);
      await trayManager.setToolTip('Antigravity Auto Focus & Sound');
      await _rebuildMenu();
      _initialized = true;
    } catch (_) {}
  }

  Future<void> updateState({
    required bool minimizeToTray,
    required bool autoFocusEnabled,
    required bool isMonitoring,
  }) async {
    _minimizeToTray = minimizeToTray;
    _autoFocusEnabled = autoFocusEnabled;
    _isMonitoring = isMonitoring;
    if (!_initialized) return;

    try {
      await windowManager.setPreventClose(minimizeToTray);
      await _rebuildMenu();
    } catch (_) {}
  }

  Future<void> _rebuildMenu() async {
    final menu = Menu(
      items: [
        MenuItem(
          key: 'show_window',
          label: 'Open Antigravity Auto Focus & Sound',
        ),
        MenuItem.separator(),
        MenuItem.checkbox(
          key: 'toggle_autofocus',
          label: 'Auto Focus Enabled',
          checked: _autoFocusEnabled,
        ),
        MenuItem.checkbox(
          key: 'toggle_monitoring',
          label: _isMonitoring ? 'Monitoring Active' : 'Monitoring Paused',
          checked: _isMonitoring,
        ),
        MenuItem.separator(),
        MenuItem(
          key: 'quit',
          label: 'Quit',
        ),
      ],
    );
    await trayManager.setContextMenu(menu);
  }

  Future<void> showWindow() async {
    try {
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {}
  }

  @override
  void onTrayIconMouseDown() {
    showWindow();
  }

  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'show_window':
        showWindow();
      case 'toggle_autofocus':
        onToggleAutoFocus();
      case 'toggle_monitoring':
        onToggleMonitoring();
      case 'quit':
        onQuitRequested();
    }
  }

  @override
  void onWindowClose() async {
    if (_minimizeToTray) {
      await windowManager.hide();
    } else {
      await onQuitRequested();
    }
  }

  void dispose() {
    if (!_initialized) return;
    trayManager.removeListener(this);
    windowManager.removeListener(this);
  }
}
