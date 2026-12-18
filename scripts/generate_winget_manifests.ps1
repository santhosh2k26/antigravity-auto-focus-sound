<#
.SYNOPSIS
  Generates WinGet 1.6+ community repository manifests from a built installer.
.EXAMPLE
  .\scripts\generate_winget_manifests.ps1 -PackageIdentifier "Santhosh.AntigravityAutoFocusAndSound" -Version "1.0.0" -Publisher "Santhosh" -InstallerUrl "https://github.com/OWNER/REPO/releases/download/v1.0.0/AntigravityAutoFocusAndSound-Setup-1.0.0-win-x64.exe" -InstallerPath ".\dist\AntigravityAutoFocusAndSound-Setup-1.0.0-win-x64.exe"
#>
param(
  [Parameter(Mandatory = $true)][string]$PackageIdentifier,
  [Parameter(Mandatory = $true)][string]$Version,
  [Parameter(Mandatory = $true)][string]$Publisher,
  [Parameter(Mandatory = $true)][string]$InstallerUrl,
  [Parameter(Mandatory = $true)][string]$InstallerPath,
  [string]$PublisherUrl = "",
  [string]$PackageUrl = ""
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $InstallerPath)) {
  throw "Installer file not found: $InstallerPath"
}
if ($InstallerUrl -notmatch "^https://") {
  throw "InstallerUrl must be a valid https:// URL: $InstallerUrl"
}

$Sha256 = (Get-FileHash -Path $InstallerPath -Algorithm SHA256).Hash.ToUpper()
$RootDir = Split-Path -Parent $PSScriptRoot
$OutDir = Join-Path $RootDir "packaging\winget\manifests\$($PackageIdentifier.Substring(0,1).ToLower())\$($PackageIdentifier.Replace('.', '\'))\$Version"
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$VersionYaml = @"
# yaml-language-server: `$schema=https://aka.ms/winget-manifest.version.1.6.0.schema.json

PackageIdentifier: $PackageIdentifier
PackageVersion: $Version
DefaultLocale: en-US
ManifestType: version
ManifestVersion: 1.6.0
"@

$InstallerYaml = @"
# yaml-language-server: `$schema=https://aka.ms/winget-manifest.installer.1.6.0.schema.json

PackageIdentifier: $PackageIdentifier
PackageVersion: $Version
InstallerLocale: en-US
Platform:
- Windows.Desktop
MinimumOSVersion: 10.0.17763.0
InstallerType: inno
Scope: user
InstallModes:
- interactive
- silent
- silentWithProgress
UpgradeBehavior: install
Installers:
- Architecture: x64
  InstallerUrl: $InstallerUrl
  InstallerSha256: $Sha256
ManifestType: installer
ManifestVersion: 1.6.0
"@

$LocaleYaml = @"
# yaml-language-server: `$schema=https://aka.ms/winget-manifest.defaultLocale.1.6.0.schema.json

PackageIdentifier: $PackageIdentifier
PackageVersion: $Version
PackageLocale: en-US
Publisher: $Publisher
$(if ($PublisherUrl) { "PublisherUrl: $PublisherUrl" })
PackageName: Antigravity Auto Focus & Sound
$(if ($PackageUrl) { "PackageUrl: $PackageUrl" })
License: MIT
ShortDescription: Automatically focuses the Antigravity chat input on app switch or center-editor click, with a soft typing sound.
Description: >-
  Antigravity Auto Focus & Sound is a lightweight Windows desktop utility that
  automatically focuses the Antigravity IDE chat input when returning via
  Alt+Tab, clicking the center editor area, or closing editor tabs, and plays
  a soft keystroke sound when typing in the Antigravity Editor and Terminal.
Tags:
- antigravity
- productivity
- auto-focus
- keyboard
- flutter
ManifestType: defaultLocale
ManifestVersion: 1.6.0
"@

Set-Content -Path (Join-Path $OutDir "$PackageIdentifier.yaml") -Value $VersionYaml -Encoding UTF8
Set-Content -Path (Join-Path $OutDir "$PackageIdentifier.installer.yaml") -Value $InstallerYaml -Encoding UTF8
Set-Content -Path (Join-Path $OutDir "$PackageIdentifier.locale.en-US.yaml") -Value $LocaleYaml -Encoding UTF8

Write-Host "Generated WinGet manifests in: $OutDir" -ForegroundColor Green
Write-Host "InstallerSha256: $Sha256" -ForegroundColor Green
