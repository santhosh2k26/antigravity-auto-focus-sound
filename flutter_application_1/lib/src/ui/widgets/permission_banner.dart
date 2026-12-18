import 'package:flutter/material.dart';

/// Shown on macOS when Accessibility permission has not yet been granted.
class PermissionBanner extends StatelessWidget {
  const PermissionBanner({
    super.key,
    required this.onRequestPermission,
    required this.onOpenSettings,
    required this.onRefresh,
  });

  final VoidCallback onRequestPermission;
  final VoidCallback onOpenSettings;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.errorContainer.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.security_rounded,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(width: 8),
                Text(
                  'macOS Accessibility Permission Required',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onErrorContainer,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'To send the focus shortcut to Antigravity when you switch apps:\n'
              '1. Click "Request Permission" or "Open System Settings".\n'
              '2. Go to Privacy & Security → Accessibility.\n'
              '3. Enable Antigravity Auto-Focus, then click "Re-check".',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: onRequestPermission,
                  child: const Text('Request Permission'),
                ),
                OutlinedButton(
                  onPressed: onOpenSettings,
                  child: const Text('Open System Settings'),
                ),
                TextButton(
                  onPressed: onRefresh,
                  child: const Text('Re-check'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
