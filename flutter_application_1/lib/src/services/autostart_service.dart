import 'dart:io';

import 'package:launch_at_startup/launch_at_startup.dart';

/// Manages OS login-item / startup registration on Windows and macOS.
class AutostartService {
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    if (!Platform.isWindows && !Platform.isMacOS) return;

    try {
      launchAtStartup.setup(
        appName: 'Antigravity Auto Focus & Sound',
        appPath: Platform.resolvedExecutable,
      );
      _initialized = true;
    } catch (_) {}
  }

  Future<bool> setEnabled(bool enabled) async {
    if (!Platform.isWindows && !Platform.isMacOS) return false;
    try {
      await init();
      if (enabled) {
        await launchAtStartup.enable();
      } else {
        await launchAtStartup.disable();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isEnabled() async {
    if (!Platform.isWindows && !Platform.isMacOS) return false;
    try {
      await init();
      return await launchAtStartup.isEnabled();
    } catch (_) {
      return false;
    }
  }
}
