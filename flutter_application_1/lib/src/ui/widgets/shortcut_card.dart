import 'package:flutter/material.dart';

import '../../models/shortcut_config.dart';

class ShortcutCard extends StatefulWidget {
  const ShortcutCard({
    super.key,
    required this.shortcut,
    required this.isMacOS,
    required this.onShortcutChanged,
  });

  final ShortcutConfig shortcut;
  final bool isMacOS;
  final Future<bool> Function(ShortcutConfig) onShortcutChanged;

  @override
  State<ShortcutCard> createState() => _ShortcutCardState();
}

class _ShortcutCardState extends State<ShortcutCard> {
  late bool _ctrl;
  late bool _meta;
  late bool _alt;
  late bool _shift;
  late String _key;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _syncFromWidget();
  }

  @override
  void didUpdateWidget(covariant ShortcutCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shortcut != widget.shortcut) {
      _syncFromWidget();
    }
  }

  void _syncFromWidget() {
    _ctrl = widget.shortcut.ctrl;
    _meta = widget.shortcut.meta;
    _alt = widget.shortcut.alt;
    _shift = widget.shortcut.shift;
    _key = widget.shortcut.key.toUpperCase();
    _validationError = null;
  }

  Future<void> _applyCustom(ShortcutConfig candidate) async {
    if (!candidate.isSafe) {
      setState(() {
        _validationError =
            'Select at least one modifier (Ctrl/Cmd/Alt) for safety.';
      });
      return;
    }
    setState(() => _validationError = null);
    await widget.onShortcutChanged(candidate);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final defaultShortcut =
        ShortcutConfig.antigravityDefault(isMacOS: widget.isMacOS);
    final agyShortcut =
        ShortcutConfig.antigravityAgyScheme(isMacOS: widget.isMacOS);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.keyboard_command_key_rounded,
                  size: 19,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Chat Focus Shortcut',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    widget.shortcut.displayString(isMacOS: widget.isMacOS),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Direct UI Automation runs first; ${defaultShortcut.displayString(isMacOS: widget.isMacOS)} is used as fallback.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: Text(
                    'Default (${defaultShortcut.displayString(isMacOS: widget.isMacOS)})',
                  ),
                  selected: widget.shortcut == defaultShortcut,
                  onSelected: (_) => _applyCustom(defaultShortcut),
                ),
                ChoiceChip(
                  label: Text(
                    'AGY (${agyShortcut.displayString(isMacOS: widget.isMacOS)})',
                  ),
                  selected: widget.shortcut == agyShortcut,
                  onSelected: (_) => _applyCustom(agyShortcut),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChip(
                  label: Text(widget.isMacOS ? '⌃ Ctrl' : 'Ctrl'),
                  selected: _ctrl,
                  onSelected: (v) {
                    setState(() => _ctrl = v);
                    _applyCustom(_currentCandidate());
                  },
                ),
                FilterChip(
                  label: Text(widget.isMacOS ? '⌘ Cmd' : 'Win'),
                  selected: _meta,
                  onSelected: (v) {
                    setState(() => _meta = v);
                    _applyCustom(_currentCandidate());
                  },
                ),
                FilterChip(
                  label: Text(widget.isMacOS ? '⌥ Opt' : 'Alt'),
                  selected: _alt,
                  onSelected: (v) {
                    setState(() => _alt = v);
                    _applyCustom(_currentCandidate());
                  },
                ),
                FilterChip(
                  label: const Text('Shift'),
                  selected: _shift,
                  onSelected: (v) {
                    setState(() => _shift = v);
                    _applyCustom(_currentCandidate());
                  },
                ),
                DropdownButton<String>(
                  value: ShortcutConfig.allowedKeys.contains(_key) ? _key : 'L',
                  underline: const SizedBox.shrink(),
                  items: ShortcutConfig.allowedKeys
                      .map(
                        (k) => DropdownMenuItem<String>(
                          value: k,
                          child: Text(k),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() => _key = val);
                    _applyCustom(_currentCandidate());
                  },
                ),
              ],
            ),
            if (_validationError != null) ...[
              const SizedBox(height: 8),
              Text(
                _validationError!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  ShortcutConfig _currentCandidate() => ShortcutConfig(
        key: _key,
        ctrl: _ctrl,
        meta: _meta,
        alt: _alt,
        shift: _shift,
      );
}
