import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/models/insights.dart';
import 'package:feedlock/models/limit_settings.dart';

void main() {
  group('LimitSettings', () {
    test('fromMap parses nested surface configs and dailyGoalMinutes', () {
      final settings = LimitSettings.fromMap({
        'reels': {
          'mode': 'staged',
          'limit': 15,
          'graceEnabled': true,
          'earnEnabled': false,
        },
        'posts': {
          'mode': 'off',
          'limit': 0,
          'graceEnabled': false,
          'earnEnabled': true,
        },
        'dailyGoalMinutes': 45,
      });

      expect(settings.reels.mode, LimitMode.staged);
      expect(settings.reels.limit, 15);
      expect(settings.reels.graceEnabled, isTrue);
      expect(settings.reels.earnEnabled, isFalse);

      expect(settings.posts.mode, LimitMode.off);
      expect(settings.posts.limit, 0);
      expect(settings.posts.graceEnabled, isFalse);
      expect(settings.posts.earnEnabled, isTrue);

      expect(settings.dailyGoalMinutes, 45);
    });

    test('fromMap handles uppercase mode and clamps out-of-range values', () {
      final settings = LimitSettings.fromMap({
        'reels': {
          'mode': 'STAGED',
          'limit': 500,
        },
        'posts': {
          'mode': 'unknown',
          'limit': -5,
        },
        'dailyGoalMinutes': 2,
      });

      expect(settings.reels.mode, LimitMode.staged);
      expect(settings.reels.limit, 200);
      expect(settings.posts.mode, LimitMode.off);
      expect(settings.posts.limit, 0);
      expect(settings.dailyGoalMinutes, 10);
    });

    test('fromMap falls back to defaults for empty map', () {
      final settings = LimitSettings.fromMap({});
      final defaults = LimitSettings.defaults();

      expect(settings.reels.mode, defaults.reels.mode);
      expect(settings.reels.limit, defaults.reels.limit);
      expect(settings.reels.graceEnabled, defaults.reels.graceEnabled);
      expect(settings.reels.earnEnabled, defaults.reels.earnEnabled);
      expect(settings.posts.mode, defaults.posts.mode);
      expect(settings.dailyGoalMinutes, defaults.dailyGoalMinutes);
    });

    test('toMap serializes all fields for round-trip', () {
      const settings = LimitSettings(
        reels: SurfaceLimitConfig(
          mode: LimitMode.staged,
          limit: 12,
          graceEnabled: false,
          earnEnabled: true,
        ),
        posts: SurfaceLimitConfig(
          mode: LimitMode.off,
          limit: 0,
          graceEnabled: true,
          earnEnabled: false,
        ),
        dailyGoalMinutes: 60,
      );

      final map = settings.toMap();
      final roundTrip = LimitSettings.fromMap(map);

      expect(roundTrip.reels.mode, LimitMode.staged);
      expect(roundTrip.reels.limit, 12);
      expect(roundTrip.reels.graceEnabled, isFalse);
      expect(roundTrip.reels.earnEnabled, isTrue);
      expect(roundTrip.posts.mode, LimitMode.off);
      expect(roundTrip.posts.limit, 0);
      expect(roundTrip.posts.graceEnabled, isTrue);
      expect(roundTrip.posts.earnEnabled, isFalse);
      expect(roundTrip.dailyGoalMinutes, 60);
    });
  });

  group('InsightsData', () {
    test('fromMap parses normal values', () {
      final insights = InsightsData.fromMap({
        'todayMinutes': 22,
        'goalMinutes': 30,
        'streakDays': 5,
        'timeSavedMinutes': 40,
        'reelsUsed': 8,
        'reelsLimit': 10,
        'postsUsed': 3,
        'postsLimit': 20,
      });

      expect(insights.todayMinutes, 22);
      expect(insights.goalMinutes, 30);
      expect(insights.streakDays, 5);
      expect(insights.timeSavedMinutes, 40);
      expect(insights.reelsUsed, 8);
      expect(insights.reelsLimit, 10);
      expect(insights.postsUsed, 3);
      expect(insights.postsLimit, 20);
    });

    test('fromMap preserves null timeSavedMinutes for collecting data state', () {
      final insights = InsightsData.fromMap({
        'todayMinutes': 10,
        'goalMinutes': 30,
        'streakDays': 1,
        'timeSavedMinutes': null,
        'reelsUsed': 2,
        'reelsLimit': 0,
        'postsUsed': 0,
        'postsLimit': -1,
      });

      expect(insights.timeSavedMinutes, isNull);
      expect(insights.reelsLimit, 0);
      expect(insights.postsLimit, -1);
    });

    test('fromMap handles empty map with zero/null defaults', () {
      final insights = InsightsData.fromMap({});

      expect(insights.todayMinutes, 0);
      expect(insights.goalMinutes, 0);
      expect(insights.streakDays, 0);
      expect(insights.timeSavedMinutes, isNull);
      expect(insights.reelsUsed, 0);
      expect(insights.reelsLimit, 0);
      expect(insights.postsUsed, 0);
      expect(insights.postsLimit, 0);
    });

    test('empty factory returns zeroed insights with null timeSavedMinutes', () {
      final empty = InsightsData.empty();

      expect(empty.todayMinutes, 0);
      expect(empty.goalMinutes, 0);
      expect(empty.streakDays, 0);
      expect(empty.timeSavedMinutes, isNull);
      expect(empty.reelsUsed, 0);
      expect(empty.reelsLimit, 0);
      expect(empty.postsUsed, 0);
      expect(empty.postsLimit, 0);
    });
  });
}
