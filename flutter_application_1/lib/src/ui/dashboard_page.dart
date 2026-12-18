import 'package:flutter/material.dart';

import '../controllers/autofocus_controller.dart';
import 'widgets/detection_card.dart';
import 'widgets/permission_banner.dart';
import 'widgets/settings_card.dart';
import 'widgets/shortcut_card.dart';
import 'widgets/status_header.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key, required this.controller});

  final AutoFocusController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final status = controller.status;
        final settings = controller.settings;
        final showPermissionBanner =
            controller.isMacOS && !status.hasAccessibilityPermission;

        return Scaffold(
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 680;
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 880),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showPermissionBanner) ...[
                            PermissionBanner(
                              onRequestPermission:
                                  controller.requestAccessibilityPermission,
                              onOpenSettings:
                                  controller.openAccessibilitySettings,
                              onRefresh:
                                  controller.refreshAccessibilityPermission,
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (controller.availableUpdate != null) ...[
                            Card(
                              child: ListTile(
                                leading: const Icon(Icons.system_update_rounded),
                                title: Text(
                                  'Update available: v${controller.availableUpdate!.latestVersion}',
                                ),
                                subtitle: Text(
                                  'Current: v${controller.currentVersion} • Download from ${controller.availableUpdate!.releaseUrl}',
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          StatusHeader(
                            status: status,
                            autoFocusEnabled: settings.autoFocusEnabled,
                            onToggleAutoFocus: controller.setAutoFocusEnabled,
                            onToggleMonitoring: () {
                              if (status.isMonitoring) {
                                controller.stopMonitoring();
                              } else {
                                controller.startMonitoring();
                              }
                            },
                          ),
                          const SizedBox(height: 14),
                          if (isWide)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: DetectionCard(status: status)),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: ShortcutCard(
                                    shortcut: settings.shortcut,
                                    isMacOS: controller.isMacOS,
                                    onShortcutChanged: controller.setShortcut,
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            DetectionCard(status: status),
                            const SizedBox(height: 14),
                            ShortcutCard(
                              shortcut: settings.shortcut,
                              isMacOS: controller.isMacOS,
                              onShortcutChanged: controller.setShortcut,
                            ),
                          ],
                          const SizedBox(height: 14),
                          SettingsCard(
                            settings: settings,
                            isMacOS: controller.isMacOS,
                            onDelayChanged: controller.setActivationDelayMs,
                            onStartWithSystemChanged:
                                controller.setStartWithSystem,
                            onMinimizeToTrayChanged:
                                controller.setMinimizeToTray,
                            onFocusOnCenterClickChanged:
                                controller.setFocusOnCenterClick,
                            onTypingSoundEnabledChanged:
                                controller.setTypingSoundEnabled,
                            onTypingSoundVolumeChanged:
                                controller.setTypingSoundVolume,
                            onTestTypingSound: controller.playTestTypingSound,
                          ),
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: controller.quitApp,
                              icon: const Icon(Icons.power_settings_new_rounded),
                              label: const Text('Quit Application'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}
