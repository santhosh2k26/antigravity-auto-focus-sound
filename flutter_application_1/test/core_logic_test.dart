import 'package:flutter_application_1/src/models/app_settings.dart';
import 'package:flutter_application_1/src/models/shortcut_config.dart';
import 'package:flutter_application_1/src/services/app_matcher.dart';
import 'package:flutter_application_1/src/services/update_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AntigravityAppMatcher', () {
    test('matches Windows Antigravity processes and rejects browsers/explorer', () {
      expect(
        AntigravityAppMatcher.isWindowsAntigravity(
          processName: 'Antigravity IDE.exe',
          windowTitle: 'main.dart - Antigravity IDE',
        ),
        isTrue,
      );
      expect(
        AntigravityAppMatcher.isWindowsAntigravity(
          processName: 'Antigravity.exe',
        ),
        isTrue,
      );

      // Must never match browsers or Explorer even if title contains "Antigravity"
      expect(
        AntigravityAppMatcher.isWindowsAntigravity(
          processName: 'chrome.exe',
          windowTitle: 'Antigravity Docs - Google Chrome',
        ),
        isFalse,
      );
      expect(
        AntigravityAppMatcher.isWindowsAntigravity(
          processName: 'msedge.exe',
          windowTitle: 'Antigravity',
        ),
        isFalse,
      );
      expect(
        AntigravityAppMatcher.isWindowsAntigravity(
          processName: 'explorer.exe',
          windowTitle: 'Antigravity Auto-Focus Typing Plugin',
        ),
        isFalse,
      );
      expect(
        AntigravityAppMatcher.isWindowsAntigravity(
          processName: 'antigravity_task_notifier.exe',
        ),
        isFalse,
      );
      expect(
        AntigravityAppMatcher.isWindowsAntigravity(
          processName: 'antigravity-autofocus.exe',
        ),
        isFalse,
      );
    });

    test('matches macOS Antigravity bundle IDs and rejects Finder/Safari/Chrome', () {
      expect(
        AntigravityAppMatcher.isMacOSAntigravity(
          bundleIdentifier: 'com.google.antigravity-ide',
          localizedName: 'Antigravity IDE',
        ),
        isTrue,
      );
      expect(
        AntigravityAppMatcher.isMacOSAntigravity(
          bundleIdentifier: 'com.google.antigravity',
          localizedName: 'Antigravity',
        ),
        isTrue,
      );
      expect(
        AntigravityAppMatcher.isMacOSAntigravity(
          bundleIdentifier: 'com.apple.finder',
          localizedName: 'Finder',
        ),
        isFalse,
      );
      expect(
        AntigravityAppMatcher.isMacOSAntigravity(
          bundleIdentifier: 'com.google.Chrome',
          localizedName: 'Google Chrome',
        ),
        isFalse,
      );
      expect(
        AntigravityAppMatcher.isMacOSAntigravity(
          bundleIdentifier: 'com.example.antigravity-autofocus',
          localizedName: 'Antigravity Auto-Focus',
        ),
        isFalse,
      );
    });
  });

  group('ShortcutConfig', () {
    test('provides verified Windows and macOS defaults', () {
      final winDefault = ShortcutConfig.antigravityDefault(isMacOS: false);
      expect(winDefault.key, 'L');
      expect(winDefault.ctrl, isTrue);
      expect(winDefault.meta, isFalse);
      expect(winDefault.isSafe, isTrue);
      expect(winDefault.windowsVirtualKey, 0x4C);

      final macDefault = ShortcutConfig.antigravityDefault(isMacOS: true);
      expect(macDefault.key, 'L');
      expect(macDefault.ctrl, isFalse);
      expect(macDefault.meta, isTrue);
      expect(macDefault.isSafe, isTrue);
      expect(macDefault.macOSKeyCode, 0x25);
    });

    test('blocks unsafe shortcuts such as Enter or bare letters', () {
      const enterShortcut = ShortcutConfig(key: 'ENTER', ctrl: true);
      expect(enterShortcut.isSafe, isFalse);

      const bareLetter = ShortcutConfig(key: 'L');
      expect(bareLetter.isSafe, isFalse);

      const fnKey = ShortcutConfig(key: 'F6');
      expect(fnKey.isSafe, isTrue);
    });

    test('round-trips JSON serialization', () {
      const original = ShortcutConfig(key: 'I', ctrl: true, shift: true);
      final parsed = ShortcutConfig.fromJson(original.toJson());
      expect(parsed, original);
    });
  });

  group('AppSettings', () {
    test('clamps activationDelayMs and pollIntervalMs safely', () {
      final settings = AppSettings.defaults(isMacOS: false).copyWith(
        activationDelayMs: 1,
        pollIntervalMs: 5000,
      );
      expect(settings.activationDelayMs, 5);
      expect(settings.pollIntervalMs, 1000);
    });
  });

  group('UpdateService', () {
    test('uses the 1.0.10 application version by default', () {
      expect(UpdateService.currentVersion, '1.0.10');
      expect(
        UpdateService.isNewerVersion('1.0.10', UpdateService.currentVersion),
        isFalse,
      );
    });

    test('compares semantic versions accurately', () {
      expect(UpdateService.isNewerVersion('1.0.1', '1.0.0'), isTrue);
      expect(UpdateService.isNewerVersion('v1.2.0', '1.1.9'), isTrue);
      expect(UpdateService.isNewerVersion('1.0.0', '1.0.0'), isFalse);
      expect(UpdateService.isNewerVersion('0.9.9', '1.0.0'), isFalse);
    });
  });
}
