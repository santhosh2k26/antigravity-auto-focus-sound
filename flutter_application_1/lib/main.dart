import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'src/controllers/autofocus_controller.dart';
import 'src/services/autostart_service.dart';
import 'src/services/platform_monitor_service.dart';
import 'src/services/settings_service.dart';
import 'src/ui/dashboard_page.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final startMinimized = args.contains('--minimized');

  final controller = AutoFocusController(
    monitorService: createPlatformMonitorService(),
    settingsService: SettingsService(),
    autostartService: AutostartService(),
  );
  await controller.initialize();
  final hideOnStartup = startMinimized && controller.isTrayAvailable;

  if (Platform.isWindows || Platform.isMacOS) {
    try {
      await windowManager.ensureInitialized();
      const windowOptions = WindowOptions(
        size: Size(860, 740),
        minimumSize: Size(560, 540),
        center: true,
        title: 'Antigravity Auto Focus & Sound',
      );
      unawaited(
        windowManager.waitUntilReadyToShow(windowOptions, () async {
          if (hideOnStartup) {
            await windowManager.hide();
          } else {
            await windowManager.show();
            await windowManager.focus();
          }
        }),
      );
    } catch (_) {}
  }

  runApp(AntigravityAutoFocusApp(controller: controller));
}

class AntigravityAutoFocusApp extends StatelessWidget {
  const AntigravityAutoFocusApp({super.key, required this.controller});

  final AutoFocusController controller;

  @override
  Widget build(BuildContext context) {
    const primary = Color(0xFF6366F1);
    const secondary = Color(0xFF06B6D4);

    return MaterialApp(
      title: 'Antigravity Auto Focus & Sound',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          secondary: secondary,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF3F6FC),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          secondary: secondary,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF0B0F19),
        cardTheme: CardThemeData(
          elevation: 0,
          color: const Color(0xFF131A2A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFF232D45)),
          ),
        ),
      ),
      home: DashboardPage(controller: controller),
    );
  }
}
