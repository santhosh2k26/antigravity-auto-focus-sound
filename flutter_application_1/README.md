# Antigravity Auto-Focus

A lightweight cross-platform Flutter desktop utility for **Windows 10/11** and **macOS (Intel & Apple Silicon)** that automatically focuses the Antigravity chat input whenever you switch back to Antigravity (e.g., via `Alt + Tab` or `Cmd + Tab`).

## Verified Antigravity Focus Mechanism

Inspected directly from Antigravity IDE (`resources/app/extensions/agy/package.json`):
- **Command**: `antigravity.toggleChatFocus`
- **Default (`vscode` keybinding scheme)**:
  - **Windows / Linux**: `Ctrl + L`
  - **macOS**: `Cmd + L`
- **AGY Scheme (`antigravity.keybindingScheme == 'agy'`)**:
  - **Windows / Linux**: `Ctrl + I`
  - **macOS**: `Cmd + I`
- **Identifiers**:
  - **Windows process**: `Antigravity IDE.exe` / `Antigravity.exe`
  - **macOS bundle ID**: `com.google.antigravity-ide` / `com.google.antigravity`

## Architecture

- `lib/src/models/` — `ShortcutConfig` (with safety validation blocking `Enter`/`Return` and bare keys), `AppSettings`, and `MonitorStatus`.
- `lib/src/services/app_matcher.dart` — Safe process/bundle-ID matching that explicitly excludes browsers (`chrome.exe`, `msedge.exe`, `Safari`, etc.) and file managers (`explorer.exe`, `Finder`).
- `lib/src/services/windows_monitor_service.dart` — Dart FFI + Win32 (`GetForegroundWindow`, `QueryFullProcessImageName`, `GetAsyncKeyState`, `SendInput`). Waits for `Alt`/`Win` release after `Alt+Tab` and re-verifies foreground HWND before sending input.
- `lib/src/services/macos_monitor_service.dart` + `macos/Runner/FocusMonitorPlugin.swift` — Event-driven `NSWorkspace.didActivateApplicationNotification`, `AXIsProcessTrusted` permission checks, and PID-targeted `CGEvent` dispatch (`postToPid`).
- `lib/src/services/tray_service.dart` & `autostart_service.dart` — System tray (Windows), menu bar (macOS), minimize-to-tray, and launch-at-startup.
- `lib/src/ui/` — Material 3 dashboard with Auto Focus toggle, live detection status, custom shortcut configurator, activation delay slider, and macOS Accessibility permission guide.

## Build Instructions

### Windows 10 / 11

Prerequisites:
1. Enable **Windows Developer Mode** (`start ms-settings:developers`) so Flutter plugin symlinks work.
2. Install **Visual Studio 2022** with the **Desktop development with C++** workload.

Build & run:
```powershell
cd flutter_application_1
flutter pub get
flutter run -d windows
# Or build a release executable:
flutter build windows --release
```

### macOS (Intel & Apple Silicon)

Prerequisites:
1. Install **Xcode** (with Command Line Tools) and **CocoaPods** (`brew install cocoapods`).
2. Note that `macos/Runner/DebugProfile.entitlements` and `Release.entitlements` set `com.apple.security.app-sandbox` to `false` so `CGEvent` and `AXIsProcessTrusted` can interact with Antigravity.

Build & run:
```bash
cd flutter_application_1
flutter pub get
flutter run -d macos
# Or build a universal release .app:
flutter build macos --release
```

On first launch on macOS, grant Accessibility permission in **System Settings → Privacy & Security → Accessibility** for **Antigravity Auto-Focus**.
