class InsightsData {
  final int todayMinutes;
  final int goalMinutes;
  final int streakDays;
  final int? timeSavedMinutes;

  const InsightsData({
    required this.todayMinutes,
    required this.goalMinutes,
    required this.streakDays,
    required this.timeSavedMinutes,
  });

  factory InsightsData.empty() {
    return const InsightsData(
      todayMinutes: 0,
      goalMinutes: 0,
      streakDays: 0,
      timeSavedMinutes: null,
    );
  }

  factory InsightsData.fromMap(Map<Object?, Object?> map) {
    return InsightsData(
      todayMinutes: _toInt(map['todayMinutes']),
      goalMinutes: _toInt(map['goalMinutes']),
      streakDays: _toInt(map['streakDays']),
      timeSavedMinutes: _toNullableInt(map['timeSavedMinutes']),
    );
  }

  static int _toInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }

  static int? _toNullableInt(Object? value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return null;
  }
}
