class LimitSettings {
  static const int minDailyGoalMinutes = 10;
  static const int maxDailyGoalMinutes = 600;
  static const int defaultDailyGoalMinutes = 60;

  final int dailyGoalMinutes;

  const LimitSettings({
    required this.dailyGoalMinutes,
  });

  factory LimitSettings.defaults() {
    return const LimitSettings(
      dailyGoalMinutes: defaultDailyGoalMinutes,
    );
  }

  factory LimitSettings.fromMap(Map<Object?, Object?> map) {
    return LimitSettings(
      dailyGoalMinutes: _toInt(
        map['dailyGoalMinutes'],
        fallback: defaultDailyGoalMinutes,
      ).clamp(minDailyGoalMinutes, maxDailyGoalMinutes),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'dailyGoalMinutes':
          dailyGoalMinutes.clamp(minDailyGoalMinutes, maxDailyGoalMinutes),
    };
  }

  LimitSettings copyWith({
    int? dailyGoalMinutes,
  }) {
    return LimitSettings(
      dailyGoalMinutes: (dailyGoalMinutes ?? this.dailyGoalMinutes)
          .clamp(minDailyGoalMinutes, maxDailyGoalMinutes),
    );
  }

  static int _toInt(Object? value, {required int fallback}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return fallback;
  }
}
