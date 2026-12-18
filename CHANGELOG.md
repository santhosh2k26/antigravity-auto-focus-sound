# Changelog

All notable changes to **Antigravity Auto Focus & Sound** are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/).

## [1.0.10] - 2026-12-18

### Fixed
- Keep extension-triggered Windows helper launches hidden in the system tray instead of showing the dashboard over Antigravity.
- Fall back to showing the dashboard if system tray setup fails, so the helper remains accessible.

## [1.0.9] - 2026-12-18

### Fixed
- Prevent extra audio worker threads from being created for every keystroke and avoid reusing buffers while waveOut is still playing them.
- Balance Windows UI Automation COM initialization and prevent overlapping foreground polling.
- Stop only the helper process launched from this extension's configured path.
- Report the correct installed version to the update checker.

## [1.0.8] - 2026-12-18

### Fixed
- Restore chat input focus after navigating Antigravity workbench pages, editor tabs, and Explorer items.

## [1.0.0] - 2026-12-07

### Added
- Cross-platform Flutter desktop utility for Windows 10/11 (x64) and macOS (Intel & Apple Silicon).
- Automatic Antigravity chat input focus on `Alt + Tab` / window switch, center-editor click, and closing the last editor tab.
- Windows UI Automation (`IUIAutomation`) + macOS `AXUIElement` inspection so chat focus never toggles off or misfires in Terminal/Editor.
- Cute, soft synthesized keystroke pop sound restricted to Antigravity Editor & Terminal (silent in Chat, Chrome, and other apps), with volume slider and toggle.
- System tray / menu bar minimize, launch-at-startup, `5 ms` minimum activation delay, and single-instance Win32 mutex.
- Self-contained Antigravity IDE / VS Code `.vsix` extension bundling the Windows release helper.
- Inno Setup 6 Windows x64 installer, GitHub Actions release workflow, SHA256 checksums, WinGet manifest generator, and in-app GitHub Release update checker.
