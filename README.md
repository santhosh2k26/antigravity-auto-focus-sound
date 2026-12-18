# Antigravity Auto Focus & Sound

A lightweight cross-platform Flutter desktop utility (and Antigravity IDE extension) for **Windows 10/11 (x64)** and **macOS (Intel & Apple Silicon)** that automatically focuses the Antigravity chat input whenever you return to Antigravity, click the workbench (Explorer, editor tabs, or page content), or close the last editor tab—paired with a soft, pleasant keystroke sound in the Editor and Terminal.

## Features
- **Automatic Chat Focus**: Focuses the Antigravity chat input on `Alt + Tab` / `Cmd + Tab` return, workbench navigation clicks, or closing the last editor tab.
- **UI Automation / Accessibility First**: Uses Windows `IUIAutomation` and macOS `AXUIElement` so chat focus never toggles off or misfires in Terminal/Editor.
- **Soft Typing Sound**: Synthesized 20 ms soft pop sound plays only in the **Antigravity Editor & Terminal** (silent in Chat, Chrome, and other apps), with volume slider and ON/OFF toggle.
- **Single-Instance & Lightweight**: Named Win32 mutex prevents duplicate background processes; minimizes cleanly to the Windows system tray / macOS menu bar.
- **Configurable**: `5 ms`–`500 ms` activation delay, custom focus shortcut (`Ctrl+L` / `Cmd+L` default, `Ctrl+I` / `Cmd+I` AGY scheme), and launch-at-startup.

## System Requirements
- **Windows**: Windows 10 (1809+) or Windows 11, 64-bit (`x64`)
- **macOS**: macOS 10.15+ (Intel or Apple Silicon) with Accessibility permission

## Installation
See [INSTALLATION.md](INSTALLATION.md) for full details:
- **Direct Windows Installer**: Download `AntigravityAutoFocusAndSound-Setup-<version>-win-x64.exe` from GitHub Releases.
- **WinGet** *(pending public release & `microsoft/winget-pkgs` PR)*:
  ```powershell
  winget install <Publisher>.AntigravityAutoFocusAndSound
  ```
- **Antigravity IDE `.vsix`**: Install `antigravity-auto-focus-sound-1.0.10.vsix` via `Extensions: Install from VSIX...`.

## Upgrade & Uninstallation
- **Upgrade**: Run a newer installer over the existing installation or run `winget upgrade <Publisher>.AntigravityAutoFocusAndSound`.
- **Uninstall**: Use **Windows Settings → Apps → Antigravity Auto Focus & Sound → Uninstall** or `winget uninstall <Publisher>.AntigravityAutoFocusAndSound`.

## Building the Release Installer Locally
```powershell
.\scripts\build_release.ps1 -Version "1.0.10" -Publisher "<Publisher>"
```

## Troubleshooting
- **SmartScreen warning on unsigned builds**: Verify the `.sha256` checksum from GitHub Releases before running.
- **Chat focus doesn't trigger**: Ensure **Running** and **Auto Focus** are ON in the dashboard and the shortcut matches your Antigravity keybinding scheme (`Ctrl+L` default, `Ctrl+I` for `agy`).

## License
Licensed under the [MIT License](LICENSE).
