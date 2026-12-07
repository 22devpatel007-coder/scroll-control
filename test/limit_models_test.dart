import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/models/insights.dart';
import 'package:feedlock/models/limit_settings.dart';

void main() {
  group('LimitSettings', () {
    test('fromMap parses dailyGoalMinutes', () {
      final settings = LimitSettings.fromMap({
        'dailyGoalMinutes': 45,
      });

      expect(settings.dailyGoalMinutes, 45);
    });

    test('fromMap clamps out-of-range values', () {
      final low = LimitSettings.fromMap({'dailyGoalMinutes': 2});
      final high = LimitSettings.fromMap({'dailyGoalMinutes': 999});

      expect(low.dailyGoalMinutes, 10);
      expect(high.dailyGoalMinutes, 600);
    });

    test('fromMap falls back to defaults for empty map', () {
      final settings = LimitSettings.fromMap({});
      final defaults = LimitSettings.defaults();

      expect(settings.dailyGoalMinutes, defaults.dailyGoalMinutes);
      expect(settings.dailyGoalMinutes, 60);
    });

    test('toMap serializes dailyGoalMinutes for round-trip', () {
      const settings = LimitSettings(dailyGoalMinutes: 75);

      final map = settings.toMap();
      final roundTrip = LimitSettings.fromMap(map);

      expect(roundTrip.dailyGoalMinutes, 75);
    });
  });

  group('InsightsData', () {
    test('fromMap parses normal values', () {
      final insights = InsightsData.fromMap({
        'todayMinutes': 22,
        'goalMinutes': 60,
        'streakDays': 5,
        'timeSavedMinutes': 40,
      });

      expect(insights.todayMinutes, 22);
      expect(insights.goalMinutes, 60);
      expect(insights.streakDays, 5);
      expect(insights.timeSavedMinutes, 40);
    });

    test('fromMap preserves null timeSavedMinutes for collecting data state', () {
      final insights = InsightsData.fromMap({
        'todayMinutes': 10,
        'goalMinutes': 60,
        'streakDays': 1,
        'timeSavedMinutes': null,
      });

      expect(insights.timeSavedMinutes, isNull);
    });

    test('fromMap handles empty map with zero/null defaults', () {
      final insights = InsightsData.fromMap({});

      expect(insights.todayMinutes, 0);
      expect(insights.goalMinutes, 0);
      expect(insights.streakDays, 0);
      expect(insights.timeSavedMinutes, isNull);
    });

    test('empty factory returns zeroed insights with null timeSavedMinutes', () {
      final empty = InsightsData.empty();

      expect(empty.todayMinutes, 0);
      expect(empty.goalMinutes, 0);
      expect(empty.streakDays, 0);
      expect(empty.timeSavedMinutes, isNull);
    });
  });
}
