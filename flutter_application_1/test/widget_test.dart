import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_application_1/main.dart';
import 'package:flutter_application_1/src/controllers/autofocus_controller.dart';
import 'package:flutter_application_1/src/models/app_settings.dart';
import 'package:flutter_application_1/src/models/monitor_status.dart';
import 'package:flutter_application_1/src/models/shortcut_config.dart';
import 'package:flutter_application_1/src/services/autostart_service.dart';
import 'package:flutter_application_1/src/services/platform_monitor_service.dart';
import 'package:flutter_application_1/src/services/settings_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeMonitorService implements PlatformMonitorService {
  FakeMonitorService({required String platformName, bool hasPermission = true})
      : _status = MonitorStatus.initial(platformName: platformName)
            .copyWith(hasAccessibilityPermission: hasPermission);

  final _controller = StreamController<MonitorStatus>.broadcast();
  MonitorStatus _status;

  @override
  MonitorStatus get currentStatus => _status;

  @override
  Stream<MonitorStatus> get statusStream => _controller.stream;

  @override
  Future<bool> checkAccessibilityPermission() async =>
      _status.hasAccessibilityPermission;

  @override
  Future<void> openAccessibilitySettings() async {}

  @override
  Future<void> requestAccessibilityPermission() async {}

  @override
  Future<void> startMonitoring(AppSettings settings) async {
    _status = _status.copyWith(isMonitoring: true, activeAppName: 'Chrome');
    _controller.add(_status);
  }

  @override
  Future<void> stopMonitoring() async {
    _status = _status.copyWith(isMonitoring: false, activeAppName: 'Stopped');
    _controller.add(_status);
  }

  @override
  Future<bool> triggerFocusIfActive(ShortcutConfig shortcut) async => false;

  @override
  Future<void> playTestTypingSound() async {}

  @override
  Future<void> updateSettings(AppSettings settings) async {}

  @override
  void dispose() {
    _controller.close();
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Dashboard renders status, toggles Auto Focus and Monitoring',
      (tester) async {
    final controller = AutoFocusController(
      monitorService: FakeMonitorService(platformName: 'Windows'),
      settingsService: SettingsService(),
      autostartService: AutostartService(),
      isMacOSOverride: false,
    );
    await controller.initialize(enableTray: false);

    await tester.pumpWidget(AntigravityAutoFocusApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Antigravity Auto Focus & Sound'), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
    expect(find.text('Stop Monitor'), findsOneWidget);

    await tester.tap(find.text('Stop Monitor'));
    await tester.pumpAndSettle();
    expect(find.text('Stopped'), findsWidgets);
    expect(find.text('Start Monitor'), findsOneWidget);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(controller.settings.autoFocusEnabled, isFalse);

    controller.dispose();
  });

  testWidgets('Shows macOS Accessibility banner when permission is missing',
      (tester) async {
    final controller = AutoFocusController(
      monitorService: FakeMonitorService(
        platformName: 'macOS',
        hasPermission: false,
      ),
      settingsService: SettingsService(),
      autostartService: AutostartService(),
      isMacOSOverride: true,
    );
    await controller.initialize(enableTray: false);

    await tester.pumpWidget(AntigravityAutoFocusApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('macOS Accessibility Permission Required'), findsOneWidget);
    expect(find.text('Request Permission'), findsOneWidget);

    controller.dispose();
  });
}
