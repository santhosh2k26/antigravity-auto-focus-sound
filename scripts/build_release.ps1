<#
.SYNOPSIS
  Builds, tests, packages, optionally signs, and checksums the Windows x64 release.
.EXAMPLE
  .\scripts\build_release.ps1 -Version "1.0.10" -Publisher "Santhosh" -RepoSlug "santhosh2k26/antigravity-auto-focus-sound" -RepoUrl "https://github.com/santhosh2k26/antigravity-auto-focus-sound"
#>
param(
  [string]$Version = "1.0.10",
  [string]$Publisher = "Santhosh",
  [string]$RepoSlug = "santhosh2k26/antigravity-auto-focus-sound",
  [string]$RepoUrl = "https://github.com/santhosh2k26/antigravity-auto-focus-sound",
  [string]$CertPfxPath = $env:WINDOWS_CERT_PFX_PATH,
  [string]$CertPassword = $env:WINDOWS_CERT_PASSWORD,
  [string]$TimestampUrl = "http://timestamp.digicert.com",
  [switch]$SkipClean
)

$ErrorActionPreference = "Stop"
$RootDir = Split-Path -Parent $PSScriptRoot
$FlutterDir = Join-Path $RootDir "flutter_application_1"
$DistDir = Join-Path $RootDir "dist"
$IssPath = Join-Path $RootDir "packaging\windows\installer.iss"
$RunningExePath = Join-Path $FlutterDir "build\windows\x64\runner\Release\flutter_application_1.exe"

Write-Host "=== 1. Pre-flight Checks ===" -ForegroundColor Cyan
if (Test-Path -LiteralPath $RunningExePath) {
  Get-CimInstance Win32_Process -Filter "Name='flutter_application_1.exe'" |
    Where-Object {
      $_.ExecutablePath -and
      [string]::Equals($_.ExecutablePath, $RunningExePath, [System.StringComparison]::OrdinalIgnoreCase)
    } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

Push-Location $FlutterDir
try {
  if (-not $SkipClean) {
    Write-Host "Running flutter clean..."
    flutter clean
  }
  Write-Host "Running flutter pub get..."
  flutter pub get
  if ($LASTEXITCODE -ne 0) { throw "flutter pub get failed" }

  Write-Host "Running flutter analyze..."
  flutter analyze
  if ($LASTEXITCODE -ne 0) { throw "flutter analyze failed" }

  Write-Host "Running flutter test..."
  flutter test
  if ($LASTEXITCODE -ne 0) { throw "flutter test failed" }

  Write-Host "Building Windows x64 Release (--build-name=$Version)..."
  flutter build windows --release --build-name=$Version --build-number=1 --dart-define=APP_VERSION=$Version --dart-define=GITHUB_REPO=$RepoSlug
  if ($LASTEXITCODE -ne 0) { throw "flutter build windows --release failed" }
}
finally {
  Pop-Location
}

$ReleaseDir = Join-Path $FlutterDir "build\windows\x64\runner\Release"
$ExePath = Join-Path $ReleaseDir "flutter_application_1.exe"
if (-not (Test-Path $ExePath)) {
  throw "Expected Release executable not found at $ExePath"
}

Write-Host "=== 2. Building Windows Installer (Inno Setup) ===" -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $DistDir | Out-Null

$Iscc = Get-Command "iscc" -ErrorAction SilentlyContinue
if (-not $Iscc) {
  $Candidates = @(
    "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
    "${env:ProgramFiles}\Inno Setup 6\ISCC.exe",
    "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
  )
  foreach ($Candidate in $Candidates) {
    if (Test-Path $Candidate) {
      $Iscc = Get-Command $Candidate
      break
    }
  }
}

if (-not $Iscc) {
  Write-Warning "Inno Setup 6 (ISCC.exe) is not installed. Install with: winget install JRSoftware.InnoSetup"
  Write-Warning "Skipping .exe installer generation; raw Release bundle is at $ReleaseDir"
  exit 0
}

& $Iscc.Source `
  "/DAppVersion=$Version" `
  "/DPublisher=$Publisher" `
  "/DRepoUrl=$RepoUrl" `
  $IssPath
if ($LASTEXITCODE -ne 0) { throw "Inno Setup compilation failed" }

$InstallerPath = Join-Path $DistDir "AntigravityAutoFocusAndSound-Setup-$Version-win-x64.exe"
if (-not (Test-Path $InstallerPath)) {
  throw "Expected installer not found at $InstallerPath"
}

Write-Host "=== 3. Authenticode Code Signing (Optional) ===" -ForegroundColor Cyan
if ($CertPfxPath -and (Test-Path $CertPfxPath)) {
  $SignTool = Get-Command "signtool" -ErrorAction SilentlyContinue
  if (-not $SignTool) {
    $SdkSignTool = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\*\x64\signtool.exe" -ErrorAction SilentlyContinue | Select-Object -Last 1
    if ($SdkSignTool) { $SignTool = Get-Command $SdkSignTool.FullName }
  }
  if (-not $SignTool) {
    throw "signtool.exe not found in PATH or Windows 10 SDK."
  }
  & $SignTool.Source sign /f $CertPfxPath /p $CertPassword /fd SHA256 /tr $TimestampUrl /td SHA256 $InstallerPath
  if ($LASTEXITCODE -ne 0) { throw "signtool failed" }

  $sig = Get-AuthenticodeSignature -FilePath $InstallerPath
  Write-Host "Signature Status: $($sig.Status)"
  if ($sig.Status -ne "Valid") {
    throw "Authenticode signature verification failed: $($sig.Status)"
  }
} else {
  Write-Warning "No signing certificate configured (WINDOWS_CERT_PFX_PATH not set). Installer is UNSIGNED."
}

Write-Host "=== 4. Generating SHA256 Checksum ===" -ForegroundColor Cyan
$Hash = (Get-FileHash -Path $InstallerPath -Algorithm SHA256).Hash.ToUpper()
$ChecksumFile = "$InstallerPath.sha256"
"$Hash  $(Split-Path -Leaf $InstallerPath)" | Out-File -FilePath $ChecksumFile -Encoding ascii -NoNewline

Write-Host "Installer: $InstallerPath" -ForegroundColor Green
Write-Host "SHA256:    $Hash" -ForegroundColor Green
Write-Host "Checksum:  $ChecksumFile" -ForegroundColor Green
