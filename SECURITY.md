# Security Policy

## Supported Versions
| Version | Supported |
| --- | --- |
| 1.0.x | Yes |

## Security & Privacy Design
- **No keystroke logging**: The low-level keyboard hook (`WH_KEYBOARD_LL`) only checks whether Antigravity Editor/Terminal is focused to play a local audio buffer. Keystroke characters are never recorded, stored, or transmitted.
- **Targeted input**: Focus shortcuts and UI Automation calls verify the foreground process/bundle ID and `HWND`/`PID` before acting, and disallow `Enter`/`Return` shortcuts.
- **Authenticode & SHA256**: Official releases include `.sha256` checksums. When signed with a trusted Authenticode certificate, verify via `Get-AuthenticodeSignature`.

## SmartScreen Notice
Unsigned or newly published Windows installers may trigger Microsoft Defender SmartScreen until the signing certificate builds reputation (or an EV / Azure Trusted Signing certificate is used). Never disable Windows Defender to bypass warnings; verify the SHA256 checksum from the official GitHub Release instead.

## Reporting a Vulnerability
Please report security issues privately via the repository's GitHub Security Advisories page rather than opening a public issue.
