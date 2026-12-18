# WinGet Publishing Guide

This folder stores generated [WinGet](https://github.com/microsoft/winget-pkgs) 1.6.0 manifests.

## Prerequisites
1. A public **GitHub Release** containing `AntigravityAutoFocusAndSound-Setup-<version>-win-x64.exe`.
2. Confirmed `PackageIdentifier` (format: `Publisher.ApplicationName`, e.g., `Santhosh.AntigravityAutoFocusAndSound`).
3. Real `SHA256` hash computed from the published installer.

## Generate Manifests Locally
```powershell
.\scripts\generate_winget_manifests.ps1 `
  -PackageIdentifier "<Publisher>.AntigravityAutoFocusAndSound" `
  -Version "1.0.0" `
  -Publisher "<Publisher>" `
  -InstallerUrl "https://github.com/<owner>/<repo>/releases/download/v1.0.0/AntigravityAutoFocusAndSound-Setup-1.0.0-win-x64.exe" `
  -InstallerPath ".\dist\AntigravityAutoFocusAndSound-Setup-1.0.0-win-x64.exe"
```

## Validate & Submit to `microsoft/winget-pkgs`
```powershell
winget validate --manifest .\packaging\winget\manifests\...\1.0.0
```
After validation passes, fork `https://github.com/microsoft/winget-pkgs`, copy the generated `manifests/<letter>/<Publisher>/<App>/<Version>/` folder into the fork, and open a Pull Request (or use `wingetcreate submit`).
