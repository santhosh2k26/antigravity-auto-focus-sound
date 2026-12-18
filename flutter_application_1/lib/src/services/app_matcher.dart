/// Safely identifies whether the active foreground application is Antigravity.
///
/// Uses process executable names (Windows) and bundle identifiers / app names
/// (macOS) rather than window titles alone, so browsers or file managers with
/// "Antigravity" in a tab or folder name never trigger a false positive.
class AntigravityAppMatcher {
  static const Set<String> _windowsProcessNames = {
    'antigravity ide.exe',
    'antigravity.exe',
    'antigravity-ide.exe',
  };

  static const Set<String> _macBundleIds = {
    'com.google.antigravity-ide',
    'com.google.antigravity',
    'com.google.antigravity.ide',
  };

  static const Set<String> _macAppNames = {
    'antigravity',
    'antigravity ide',
    'antigravity 2.0',
  };

  /// Explicitly excluded process/bundle names (browsers, file managers, terminals)
  /// to guarantee we never send shortcuts to the wrong application.
  static const Set<String> _excludedProcesses = {
    'chrome.exe',
    'msedge.exe',
    'firefox.exe',
    'brave.exe',
    'opera.exe',
    'vivaldi.exe',
    'explorer.exe',
    'finder',
    'safari',
    'google chrome',
    'microsoft edge',
    'arc',
    'com.apple.finder',
    'com.apple.safari',
    'com.google.chrome',
  };

  /// Returns `true` if a Windows foreground process is Antigravity.
  static bool isWindowsAntigravity({
    required String processName,
    String windowTitle = '',
  }) {
    final normalizedProc = processName.trim().toLowerCase();
    if (normalizedProc.isEmpty) return false;
    if (_excludedProcesses.contains(normalizedProc)) return false;

    if (_windowsProcessNames.contains(normalizedProc)) {
      return true;
    }

    // Match Electron-packaged variants like "antigravity*.exe" but never
    // match unrelated helpers like "antigravity_task_notifier.exe" or
    // "antigravity-autofocus.exe" (this utility itself!).
    if (normalizedProc.startsWith('antigravity') &&
        normalizedProc.endsWith('.exe') &&
        !normalizedProc.contains('autofocus') &&
        !normalizedProc.contains('auto-focus') &&
        !normalizedProc.contains('notifier') &&
        !normalizedProc.contains('helper')) {
      return true;
    }

    return false;
  }

  /// Returns `true` if a macOS frontmost application is Antigravity.
  static bool isMacOSAntigravity({
    required String bundleIdentifier,
    required String localizedName,
  }) {
    final bundle = bundleIdentifier.trim().toLowerCase();
    final name = localizedName.trim().toLowerCase();

    if (_excludedProcesses.contains(bundle) ||
        _excludedProcesses.contains(name)) {
      return false;
    }

    // Never match our own utility app.
    if (bundle.contains('autofocus') || name.contains('auto-focus')) {
      return false;
    }

    if (bundle.isNotEmpty && _macBundleIds.contains(bundle)) {
      return true;
    }
    if (bundle.startsWith('com.google.antigravity')) {
      return true;
    }
    if (_macAppNames.contains(name)) {
      return true;
    }
    return false;
  }
}
