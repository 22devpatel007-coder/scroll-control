class DailyStats {
  final String dayKey;
  final int opens;
  final int scrollMillis;
  final int reels;
  final int posts;
  final int tasksDone;

  const DailyStats({
    required this.dayKey,
    required this.opens,
    required this.scrollMillis,
    required this.reels,
    required this.posts,
    required this.tasksDone,
  });

  factory DailyStats.fromMap(Map<Object?, Object?> map) {
    final rawDayKey = map['dayKey'];
    return DailyStats(
      dayKey: rawDayKey is String ? rawDayKey : '',
      opens: _toInt(map['opens']),
      scrollMillis: _toInt(map['scrollMillis']),
      reels: _toInt(map['reels']),
      posts: _toInt(map['posts']),
      tasksDone: _toInt(map['tasksDone']),
    );
  }

  factory DailyStats.empty(String dayKey) {
    return DailyStats(
      dayKey: dayKey,
      opens: 0,
      scrollMillis: 0,
      reels: 0,
      posts: 0,
      tasksDone: 0,
    );
  }

  int get scrollMinutes => scrollMillis ~/ 60000;

  static int _toInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }
}
