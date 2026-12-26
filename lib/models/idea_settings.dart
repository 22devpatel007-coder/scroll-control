class IdeaSettings {
  final bool captureEnabled;
  final bool remindersEnabled;
  final List<int> times;
  final bool notificationsAllowed;
  final int? nextReminderAt;

  const IdeaSettings({
    required this.captureEnabled,
    required this.remindersEnabled,
    required this.times,
    required this.notificationsAllowed,
    this.nextReminderAt,
  });

  static const IdeaSettings defaults = IdeaSettings(
    captureEnabled: false,
    remindersEnabled: false,
    times: [600, 840, 1200],
    notificationsAllowed: true,
    nextReminderAt: null,
  );

  factory IdeaSettings.fromMap(Map<dynamic, dynamic> map) {
    final rawTimes = map['times'];
    List<int> parsedTimes;
    if (rawTimes is List) {
      final collected = <int>[];
      for (final item in rawTimes) {
        if (item is num) {
          collected.add(item.toInt());
        }
      }
      parsedTimes =
          collected.isNotEmpty ? collected : const [600, 840, 1200];
    } else {
      parsedTimes = const [600, 840, 1200];
    }

    return IdeaSettings(
      captureEnabled: map['captureEnabled'] == true,
      remindersEnabled: map['remindersEnabled'] == true,
      times: parsedTimes,
      notificationsAllowed: map['notificationsAllowed'] is bool
          ? map['notificationsAllowed'] as bool
          : true,
      nextReminderAt: map['nextReminderAt'] is num
          ? (map['nextReminderAt'] as num).toInt()
          : null,
    );
  }

  IdeaSettings copyWith({
    bool? captureEnabled,
    bool? remindersEnabled,
    List<int>? times,
    bool? notificationsAllowed,
    int? nextReminderAt,
    bool clearNextReminderAt = false,
  }) {
    return IdeaSettings(
      captureEnabled: captureEnabled ?? this.captureEnabled,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      times: times ?? this.times,
      notificationsAllowed: notificationsAllowed ?? this.notificationsAllowed,
      nextReminderAt:
          clearNextReminderAt ? null : (nextReminderAt ?? this.nextReminderAt),
    );
  }
}
