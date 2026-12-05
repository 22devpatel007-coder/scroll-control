enum LimitMode {
  off,
  staged;

  static LimitMode fromWire(Object? value) {
    if (value is String && value.toLowerCase() == 'staged') {
      return LimitMode.staged;
    }
    return LimitMode.off;
  }

  String toWire() => name.toUpperCase();
}

class SurfaceLimitConfig {
  static const int minLimit = 0;
  static const int maxLimit = 200;

  final LimitMode mode;
  final int limit;
  final bool graceEnabled;
  final bool earnEnabled;

  const SurfaceLimitConfig({
    required this.mode,
    required this.limit,
    required this.graceEnabled,
    required this.earnEnabled,
  });

  factory SurfaceLimitConfig.defaults() {
    return const SurfaceLimitConfig(
      mode: LimitMode.off,
      limit: 10,
      graceEnabled: true,
      earnEnabled: true,
    );
  }

  factory SurfaceLimitConfig.fromMap(Map<Object?, Object?> map) {
    return SurfaceLimitConfig(
      mode: LimitMode.fromWire(map['mode']),
      limit: _toInt(map['limit'], fallback: 10).clamp(minLimit, maxLimit),
      graceEnabled: _toBool(map['graceEnabled'], fallback: true),
      earnEnabled: _toBool(map['earnEnabled'], fallback: true),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'mode': mode.toWire(),
      'limit': limit.clamp(minLimit, maxLimit),
      'graceEnabled': graceEnabled,
      'earnEnabled': earnEnabled,
    };
  }

  SurfaceLimitConfig copyWith({
    LimitMode? mode,
    int? limit,
    bool? graceEnabled,
    bool? earnEnabled,
  }) {
    return SurfaceLimitConfig(
      mode: mode ?? this.mode,
      limit: (limit ?? this.limit).clamp(minLimit, maxLimit),
      graceEnabled: graceEnabled ?? this.graceEnabled,
      earnEnabled: earnEnabled ?? this.earnEnabled,
    );
  }

  static int _toInt(Object? value, {required int fallback}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return fallback;
  }

  static bool _toBool(Object? value, {required bool fallback}) {
    if (value is bool) return value;
    return fallback;
  }
}

class LimitSettings {
  static const int minDailyGoalMinutes = 10;
  static const int maxDailyGoalMinutes = 600;

  final SurfaceLimitConfig reels;
  final SurfaceLimitConfig posts;
  final int dailyGoalMinutes;

  const LimitSettings({
    required this.reels,
    required this.posts,
    required this.dailyGoalMinutes,
  });

  factory LimitSettings.defaults() {
    return LimitSettings(
      reels: SurfaceLimitConfig.defaults(),
      posts: SurfaceLimitConfig.defaults(),
      dailyGoalMinutes: 30,
    );
  }

  factory LimitSettings.fromMap(Map<Object?, Object?> map) {
    final rawReels = map['reels'];
    final rawPosts = map['posts'];
    return LimitSettings(
      reels: rawReels is Map<Object?, Object?>
          ? SurfaceLimitConfig.fromMap(rawReels)
          : SurfaceLimitConfig.defaults(),
      posts: rawPosts is Map<Object?, Object?>
          ? SurfaceLimitConfig.fromMap(rawPosts)
          : SurfaceLimitConfig.defaults(),
      dailyGoalMinutes: _toInt(map['dailyGoalMinutes'], fallback: 30)
          .clamp(minDailyGoalMinutes, maxDailyGoalMinutes),
    );
  }

  Map<String, Object?> toMap() {
    return {
      'reels': reels.toMap(),
      'posts': posts.toMap(),
      'dailyGoalMinutes':
          dailyGoalMinutes.clamp(minDailyGoalMinutes, maxDailyGoalMinutes),
    };
  }

  LimitSettings copyWith({
    SurfaceLimitConfig? reels,
    SurfaceLimitConfig? posts,
    int? dailyGoalMinutes,
  }) {
    return LimitSettings(
      reels: reels ?? this.reels,
      posts: posts ?? this.posts,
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
