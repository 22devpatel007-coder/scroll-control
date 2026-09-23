class DashboardState {
  final bool isMonitoring;
  final Duration todayUsage;
  final Duration currentSession;
  final bool isCooldownActive;
  final Duration cooldownRemaining;
  final Duration lastSessionDuration;

  const DashboardState({
    required this.isMonitoring,
    required this.todayUsage,
    required this.currentSession,
    required this.isCooldownActive,
    required this.cooldownRemaining,
    required this.lastSessionDuration,
  });

  factory DashboardState.fromMap(Map<dynamic, dynamic> map) {
    return DashboardState(
      isMonitoring: map['isMonitoring'] as bool? ?? false,
      todayUsage: Duration(milliseconds: (map['todayUsageMillis'] as int?) ?? 0),
      currentSession: Duration(milliseconds: (map['currentSessionMillis'] as int?) ?? 0),
      isCooldownActive: map['isCooldownActive'] as bool? ?? false,
      cooldownRemaining: Duration(
        milliseconds: ((map['cooldownRemainingMillis'] as int?) ?? 0).clamp(0, 1 << 62),
      ),
      lastSessionDuration: Duration(
        milliseconds: (map['lastSessionDurationMillis'] as int?) ?? 0,
      ),
    );
  }

  static const DashboardState empty = DashboardState(
    isMonitoring: false,
    todayUsage: Duration.zero,
    currentSession: Duration.zero,
    isCooldownActive: false,
    cooldownRemaining: Duration.zero,
    lastSessionDuration: Duration.zero,
  );
}

/// Formats a Duration as "Xh Ym" or "Ym" (0m shown for < 1 min).
String formatDurationMinutes(Duration d) {
  final totalMinutes = d.inMinutes;
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (hours > 0) return '${hours}h ${minutes}m';
  return '${minutes}m';
}

/// Formats a Duration as "MM:SS" for countdowns.
String formatCountdown(Duration d) {
  final clamped = d.isNegative ? Duration.zero : d;
  final minutes = clamped.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = clamped.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$minutes:$seconds';
}