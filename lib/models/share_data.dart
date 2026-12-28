enum SharePeriod {
  daily,
  weekly,
  monthly;

  String get wireValue {
    switch (this) {
      case SharePeriod.daily:
        return 'daily';
      case SharePeriod.weekly:
        return 'weekly';
      case SharePeriod.monthly:
        return 'monthly';
    }
  }

  String get label {
    switch (this) {
      case SharePeriod.daily:
        return 'Daily';
      case SharePeriod.weekly:
        return 'Weekly';
      case SharePeriod.monthly:
        return 'Monthly';
    }
  }
}

class ShareCardDay {
  final int? used;
  final bool focus;

  const ShareCardDay({
    required this.used,
    required this.focus,
  });

  factory ShareCardDay.fromMap(Map<dynamic, dynamic> map) {
    return ShareCardDay(
      used: ShareCardData._toNullableInt(map['used']),
      focus: map['focus'] == true,
    );
  }
}

class ShareCardData {
  final int streak;
  final int? savedMinutes;
  final int? usedMinutes;
  final int? spentMinutes;
  final int? recordedDays;
  final int focusDays;
  final List<ShareCardDay> days;
  final int reference;
  final int tasksDone;
  final int? stepsDone;
  final int? stepsTotal;
  final int level;

  const ShareCardData({
    required this.streak,
    this.savedMinutes,
    this.usedMinutes,
    this.spentMinutes,
    this.recordedDays,
    required this.focusDays,
    required this.days,
    required this.reference,
    required this.tasksDone,
    this.stepsDone,
    this.stepsTotal,
    required this.level,
  });

  static const ShareCardData empty = ShareCardData(
    streak: 0,
    savedMinutes: null,
    usedMinutes: null,
    spentMinutes: null,
    recordedDays: 0,
    focusDays: 0,
    days: [],
    reference: 60,
    tasksDone: 0,
    stepsDone: null,
    stepsTotal: null,
    level: 1,
  );

  bool get hasRecords => days.any((d) => d.used != null);

  String get levelName {
    if (level <= 1) return 'Starter';
    if (level <= 3) return 'Focused';
    return 'Builder';
  }

  static int _toInt(dynamic value, {int fallback = 0}) {
    if (value is num && value.isFinite) return value.toInt();
    return fallback;
  }

  static int? _toNullableInt(dynamic value) {
    if (value is num && value.isFinite) return value.toInt();
    return null;
  }

  factory ShareCardData.fromMap(Map<dynamic, dynamic> map) {
    final rawStreak = _toInt(map['streak']);
    final rawFocusDays = _toInt(map['focusDays']);
    final rawReference = _toInt(map['reference'], fallback: 60);
    final rawTasksDone = _toInt(map['tasksDone']);
    final rawLevel = _toInt(map['level'], fallback: 1);

    final rawDays = map['days'];
    final days = <ShareCardDay>[];
    if (rawDays is List) {
      for (final entry in rawDays) {
        if (entry is Map) {
          days.add(ShareCardDay.fromMap(entry));
        }
      }
    }

    final rawRecordedDays = _toNullableInt(map['recordedDays']);
    return ShareCardData(
      streak: rawStreak < 0 ? 0 : rawStreak,
      savedMinutes: _toNullableInt(map['savedMinutes']),
      usedMinutes: _toNullableInt(map['usedMinutes']),
      spentMinutes: _toNullableInt(map['spentMinutes']),
      recordedDays:
          rawRecordedDays != null && rawRecordedDays < 0 ? 0 : rawRecordedDays,
      focusDays: rawFocusDays < 0 ? 0 : rawFocusDays,
      days: days,
      reference: rawReference > 0 ? rawReference : 60,
      tasksDone: rawTasksDone < 0 ? 0 : rawTasksDone,
      stepsDone: _toNullableInt(map['stepsDone']),
      stepsTotal: _toNullableInt(map['stepsTotal']),
      level: rawLevel >= 1 ? rawLevel : 1,
    );
  }
}
