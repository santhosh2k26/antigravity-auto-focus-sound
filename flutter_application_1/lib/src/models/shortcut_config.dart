import 'dart:convert';

/// Represents a keyboard shortcut used to focus the Antigravity chat input.
///
/// For safety, Enter/Return keys are disallowed so the utility can never
/// accidentally submit a chat message.
class ShortcutConfig {
  const ShortcutConfig({
    required this.key,
    this.ctrl = false,
    this.meta = false,
    this.alt = false,
    this.shift = false,
  });

  /// Primary non-modifier key (e.g. 'L', 'I', 'E', 'K').
  final String key;

  /// Control key (Ctrl on Windows, Control on macOS).
  final bool ctrl;

  /// Meta key (Windows key on Windows, Command ⌘ on macOS).
  final bool meta;

  /// Alt / Option key.
  final bool alt;

  /// Shift key.
  final bool shift;

  /// Default verified shortcut for Antigravity IDE (`vscode` keybinding scheme):
  /// `Ctrl + L` on Windows, `Cmd + L` on macOS.
  factory ShortcutConfig.antigravityDefault({required bool isMacOS}) {
    return ShortcutConfig(
      key: 'L',
      ctrl: !isMacOS,
      meta: isMacOS,
    );
  }

  /// Shortcut for Antigravity IDE when `antigravity.keybindingScheme == 'agy'`:
  /// `Ctrl + I` on Windows, `Cmd + I` on macOS.
  factory ShortcutConfig.antigravityAgyScheme({required bool isMacOS}) {
    return ShortcutConfig(
      key: 'I',
      ctrl: !isMacOS,
      meta: isMacOS,
    );
  }

  static const Set<String> allowedKeys = {
    'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M',
    'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
    '0', '1', '2', '3', '4', '5', '6', '7', '8', '9',
    'F1', 'F2', 'F3', 'F4', 'F5', 'F6', 'F7', 'F8', 'F9', 'F10', 'F11', 'F12',
    '/', ';', "'", '[', ']', '\\', ',', '.',
  };

  /// Returns true if the shortcut is safe to send (has at least one modifier
  /// and is not Enter/Return/Tab/Space/Escape).
  bool get isSafe {
    final normalized = key.trim().toUpperCase();
    if (!allowedKeys.contains(normalized)) return false;
    // Require at least one modifier for non-function keys so we never type
    // a bare character into the app.
    final isFunctionKey = normalized.startsWith('F') && normalized.length >= 2;
    if (!isFunctionKey && !ctrl && !meta && !alt) return false;
    return true;
  }

  /// Windows Virtual-Key code (`VK_*`) for [key], or null if unsupported.
  int? get windowsVirtualKey {
    final k = key.trim().toUpperCase();
    if (k.length == 1) {
      final code = k.codeUnitAt(0);
      if ((code >= 0x41 && code <= 0x5A) || (code >= 0x30 && code <= 0x39)) {
        return code;
      }
      switch (k) {
        case ';':
          return 0xBA; // VK_OEM_1
        case ',':
          return 0xBC; // VK_OEM_COMMA
        case '.':
          return 0xBE; // VK_OEM_PERIOD
        case '/':
          return 0xBF; // VK_OEM_2
        case '[':
          return 0xDB; // VK_OEM_4
        case '\\':
          return 0xDC; // VK_OEM_5
        case ']':
          return 0xDD; // VK_OEM_6
        case "'":
          return 0xDE; // VK_OEM_7
      }
    }
    if (k.startsWith('F')) {
      final num = int.tryParse(k.substring(1));
      if (num != null && num >= 1 && num <= 12) {
        return 0x70 + (num - 1); // VK_F1..VK_F12
      }
    }
    return null;
  }

  /// macOS Carbon / CGKeyCode for [key], or null if unsupported.
  int? get macOSKeyCode {
    switch (key.trim().toUpperCase()) {
      case 'A': return 0x00;
      case 'S': return 0x01;
      case 'D': return 0x02;
      case 'F': return 0x03;
      case 'H': return 0x04;
      case 'G': return 0x05;
      case 'Z': return 0x06;
      case 'X': return 0x07;
      case 'C': return 0x08;
      case 'V': return 0x09;
      case 'B': return 0x0B;
      case 'Q': return 0x0C;
      case 'W': return 0x0D;
      case 'E': return 0x0E;
      case 'R': return 0x0F;
      case 'Y': return 0x10;
      case 'T': return 0x11;
      case '1': return 0x12;
      case '2': return 0x13;
      case '3': return 0x14;
      case '4': return 0x15;
      case '6': return 0x16;
      case '5': return 0x17;
      case '9': return 0x19;
      case '7': return 0x1A;
      case '8': return 0x1C;
      case '0': return 0x1D;
      case ']': return 0x1E;
      case 'O': return 0x1F;
      case 'U': return 0x20;
      case '[': return 0x21;
      case 'I': return 0x22;
      case 'P': return 0x23;
      case 'L': return 0x25;
      case 'J': return 0x26;
      case "'": return 0x27;
      case 'K': return 0x28;
      case ';': return 0x29;
      case '\\': return 0x2A;
      case ',': return 0x2B;
      case '/': return 0x2C;
      case 'N': return 0x2D;
      case 'M': return 0x2E;
      case '.': return 0x2F;
      case 'F1': return 0x7A;
      case 'F2': return 0x78;
      case 'F3': return 0x63;
      case 'F4': return 0x76;
      case 'F5': return 0x60;
      case 'F6': return 0x61;
      case 'F7': return 0x62;
      case 'F8': return 0x64;
      case 'F9': return 0x65;
      case 'F10': return 0x6D;
      case 'F11': return 0x67;
      case 'F12': return 0x6F;
      default: return null;
    }
  }

  String displayString({required bool isMacOS}) {
    final parts = <String>[];
    if (ctrl) parts.add(isMacOS ? '⌃Ctrl' : 'Ctrl');
    if (alt) parts.add(isMacOS ? '⌥Option' : 'Alt');
    if (shift) parts.add(isMacOS ? '⇧Shift' : 'Shift');
    if (meta) parts.add(isMacOS ? '⌘Cmd' : 'Win');
    parts.add(key.toUpperCase());
    return parts.join(' + ');
  }

  ShortcutConfig copyWith({
    String? key,
    bool? ctrl,
    bool? meta,
    bool? alt,
    bool? shift,
  }) {
    return ShortcutConfig(
      key: key ?? this.key,
      ctrl: ctrl ?? this.ctrl,
      meta: meta ?? this.meta,
      alt: alt ?? this.alt,
      shift: shift ?? this.shift,
    );
  }

  Map<String, dynamic> toJson() => {
        'key': key.toUpperCase(),
        'ctrl': ctrl,
        'meta': meta,
        'alt': alt,
        'shift': shift,
      };

  factory ShortcutConfig.fromJson(Map<String, dynamic> json) {
    return ShortcutConfig(
      key: (json['key'] as String? ?? 'L').toUpperCase(),
      ctrl: json['ctrl'] as bool? ?? false,
      meta: json['meta'] as bool? ?? false,
      alt: json['alt'] as bool? ?? false,
      shift: json['shift'] as bool? ?? false,
    );
  }

  String toJsonString() => jsonEncode(toJson());

  @override
  bool operator ==(Object other) {
    return other is ShortcutConfig &&
        other.key.toUpperCase() == key.toUpperCase() &&
        other.ctrl == ctrl &&
        other.meta == meta &&
        other.alt == alt &&
        other.shift == shift;
  }

  @override
  int get hashCode => Object.hash(key.toUpperCase(), ctrl, meta, alt, shift);
}
