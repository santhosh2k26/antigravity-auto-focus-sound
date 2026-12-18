/// Live runtime status of the foreground monitor.
class MonitorStatus {
  const MonitorStatus({
    required this.isMonitoring,
    required this.isAntigravityActive,
    required this.activeAppName,
    required this.activeProcessName,
    required this.activeWindowTitle,
    required this.platformName,
    required this.hasAccessibilityPermission,
    this.lastFocusTriggeredAt,
    this.triggerCount = 0,
    this.lastError,
  });

  final bool isMonitoring;
  final bool isAntigravityActive;
  final String activeAppName;
  final String activeProcessName;
  final String activeWindowTitle;
  final String platformName;
  final bool hasAccessibilityPermission;
  final DateTime? lastFocusTriggeredAt;
  final int triggerCount;
  final String? lastError;

  factory MonitorStatus.initial({required String platformName}) {
    return MonitorStatus(
      isMonitoring: false,
      isAntigravityActive: false,
      activeAppName: 'Not monitoring',
      activeProcessName: '',
      activeWindowTitle: '',
      platformName: platformName,
      hasAccessibilityPermission: platformName != 'macOS',
      triggerCount: 0,
    );
  }

  MonitorStatus copyWith({
    bool? isMonitoring,
    bool? isAntigravityActive,
    String? activeAppName,
    String? activeProcessName,
    String? activeWindowTitle,
    String? platformName,
    bool? hasAccessibilityPermission,
    DateTime? lastFocusTriggeredAt,
    int? triggerCount,
    String? lastError,
    bool clearError = false,
  }) {
    return MonitorStatus(
      isMonitoring: isMonitoring ?? this.isMonitoring,
      isAntigravityActive: isAntigravityActive ?? this.isAntigravityActive,
      activeAppName: activeAppName ?? this.activeAppName,
      activeProcessName: activeProcessName ?? this.activeProcessName,
      activeWindowTitle: activeWindowTitle ?? this.activeWindowTitle,
      platformName: platformName ?? this.platformName,
      hasAccessibilityPermission:
          hasAccessibilityPermission ?? this.hasAccessibilityPermission,
      lastFocusTriggeredAt: lastFocusTriggeredAt ?? this.lastFocusTriggeredAt,
      triggerCount: triggerCount ?? this.triggerCount,
      lastError: clearError ? null : (lastError ?? this.lastError),
    );
  }
}
