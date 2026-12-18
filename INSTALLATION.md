# Installation Guide

## System Requirements
- **OS**: Windows 10 (1809+) or Windows 11 (x64)
- **RAM / Disk**: ~40 MB disk space, < 30 MB RAM
- **Permissions**: No administrator privileges required (per-user install)

## Option 1: Direct Windows Installer (`.exe`)
1. Download `AntigravityAutoFocusAndSound-Setup-<version>-win-x64.exe` and its `.sha256` file from GitHub Releases.
2. Verify checksum in PowerShell:
   ```powershell
   Get-FileHash .\AntigravityAutoFocusAndSound-Setup-<version>-win-x64.exe -Algorithm SHA256
   ```
3. Run the installer, choose optional Desktop / Startup shortcuts, and launch **Antigravity Auto Focus & Sound**.

## Option 2: WinGet (Once Published to `microsoft/winget-pkgs`)
```powershell
winget install <Publisher>.AntigravityAutoFocusAndSound
```
To upgrade:
```powershell
winget upgrade <Publisher>.AntigravityAutoFocusAndSound
```

## Option 3: Antigravity IDE Extension (`.vsix`)
1. Open Antigravity IDE → `Ctrl + Shift + P` → **Extensions: Install from VSIX...**
2. Select `antigravity-auto-focus-sound-1.0.1.vsix` and reload the window.

## Uninstallation
- **Installer / WinGet**: Open **Settings → Apps → Installed apps → Antigravity Auto Focus & Sound → Uninstall** (or run `winget uninstall <Publisher>.AntigravityAutoFocusAndSound`).
- **VSIX Extension**: Uninstall from the Antigravity Extensions panel.
