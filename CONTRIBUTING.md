# Contributing to Antigravity Auto Focus & Sound

Thank you for contributing!

## Prerequisites
- **Flutter SDK** (stable, `>= 3.44.0`)
- **Windows**: Visual Studio 2022 with **Desktop development with C++**, Windows Developer Mode enabled, and **Inno Setup 6** (for installer builds)
- **macOS**: Xcode + CocoaPods

## Local Development & Testing
```powershell
cd flutter_application_1
flutter pub get
flutter analyze
flutter test
flutter run -d windows
```

## Pull Request Checklist
1. Ensure `flutter analyze` reports **0 issues**.
2. Ensure `flutter test` passes all unit and widget tests.
3. Never commit signing certificates (`.pfx`, `.p12`), passwords, or API tokens.
4. Update `CHANGELOG.md` for user-facing changes.
