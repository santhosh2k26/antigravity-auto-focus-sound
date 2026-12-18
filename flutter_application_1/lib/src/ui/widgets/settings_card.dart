import 'package:flutter/material.dart';

import '../../models/app_settings.dart';

class SettingsCard extends StatelessWidget {
  const SettingsCard({
    super.key,
    required this.settings,
    required this.isMacOS,
    required this.onDelayChanged,
    required this.onStartWithSystemChanged,
    required this.onMinimizeToTrayChanged,
    required this.onFocusOnCenterClickChanged,
    required this.onTypingSoundEnabledChanged,
    required this.onTypingSoundVolumeChanged,
    required this.onTestTypingSound,
  });

  final AppSettings settings;
  final bool isMacOS;
  final ValueChanged<int> onDelayChanged;
  final ValueChanged<bool> onStartWithSystemChanged;
  final ValueChanged<bool> onMinimizeToTrayChanged;
  final ValueChanged<bool> onFocusOnCenterClickChanged;
  final ValueChanged<bool> onTypingSoundEnabledChanged;
  final ValueChanged<double> onTypingSoundVolumeChanged;
  final VoidCallback onTestTypingSound;

  static const _delayPresets = [5, 25, 50, 150, 300];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final delay = settings.activationDelayMs.clamp(5, 500);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.tune_rounded,
                  size: 19,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Behavior & System',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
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
                    '${settings.activationDelayMs} ms',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Activation Delay (starts at 5 ms)',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Slider(
              value: delay.toDouble(),
              min: 5,
              max: 500,
              divisions: 99,
              label: '${settings.activationDelayMs} ms',
              onChanged: (v) => onDelayChanged(v.round()),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _delayPresets
                  .map(
                    (preset) => ChoiceChip(
                      label: Text('$preset ms'),
                      selected: settings.activationDelayMs == preset,
                      onSelected: (_) => onDelayChanged(preset),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Focus chat after clicking the workbench'),
              subtitle: const Text(
                'Clicking the center area automatically routes typing to the chat box',
              ),
              value: settings.focusOnCenterClick,
              onChanged: onFocusOnCenterClickChanged,
            ),
            const Divider(height: 1),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Typing sound effect'),
              subtitle: const Text(
                'Play a soft pop sound in Antigravity Editor & Terminal (never in Chat)',
              ),
              value: settings.typingSoundEnabled,
              onChanged: onTypingSoundEnabledChanged,
            ),
            if (settings.typingSoundEnabled) ...[
              Row(
                children: [
                  const Icon(Icons.volume_up_rounded, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Slider(
                      value: settings.typingSoundVolume.clamp(0.0, 1.0),
                      min: 0.0,
                      max: 1.0,
                      divisions: 20,
                      label: '${(settings.typingSoundVolume * 100).round()}%',
                      onChanged: onTypingSoundVolumeChanged,
                    ),
                  ),
                  SizedBox(
                    width: 42,
                    child: Text(
                      '${(settings.typingSoundVolume * 100).round()}%',
                      textAlign: TextAlign.right,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: onTestTypingSound,
                    child: const Text('Test'),
                  ),
                ],
              ),
            ],
            const Divider(height: 1),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Start with system'),
              subtitle: Text(
                isMacOS
                    ? 'Launch automatically when you log in to macOS'
                    : 'Launch automatically when you sign in to Windows',
              ),
              value: settings.startWithSystem,
              onChanged: onStartWithSystemChanged,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                isMacOS
                    ? 'Minimize to menu bar on close'
                    : 'Minimize to system tray on close',
              ),
              subtitle: Text(
                isMacOS
                    ? 'Keep running in the macOS menu bar when closing this window'
                    : 'Keep running in the Windows system tray when closing this window',
              ),
              value: settings.minimizeToTray,
              onChanged: onMinimizeToTrayChanged,
            ),
          ],
        ),
      ),
    );
  }
}
