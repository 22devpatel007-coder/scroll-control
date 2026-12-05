import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/models/daily_stats.dart';

void main() {
  group('DailyStats', () {
    test('fromMap parses normal values', () {
      final stats = DailyStats.fromMap({
        'dayKey': '2026-12-05',
        'opens': 4,
        'scrollMillis': 720000,
        'reels': 15,
        'posts': 8,
        'tasksDone': 3,
      });

      expect(stats.dayKey, '2026-12-05');
      expect(stats.opens, 4);
      expect(stats.scrollMillis, 720000);
      expect(stats.scrollMinutes, 12);
      expect(stats.reels, 15);
      expect(stats.posts, 8);
      expect(stats.tasksDone, 3);
    });

    test('fromMap handles missing and null fields with zero/empty defaults', () {
      final stats = DailyStats.fromMap({
        'dayKey': null,
        'opens': null,
        'scrollMillis': null,
      });

      expect(stats.dayKey, '');
      expect(stats.opens, 0);
      expect(stats.scrollMillis, 0);
      expect(stats.scrollMinutes, 0);
      expect(stats.reels, 0);
      expect(stats.posts, 0);
      expect(stats.tasksDone, 0);
    });

    test('fromMap handles empty map', () {
      final stats = DailyStats.fromMap({});

      expect(stats.dayKey, '');
      expect(stats.opens, 0);
      expect(stats.scrollMillis, 0);
      expect(stats.reels, 0);
      expect(stats.posts, 0);
      expect(stats.tasksDone, 0);
    });

    test('fromMap handles large numbers', () {
      final stats = DailyStats.fromMap({
        'dayKey': '2026-12-05',
        'opens': 100000,
        'scrollMillis': 86400000,
        'reels': 99999,
        'posts': 50000,
        'tasksDone': 10000,
      });

      expect(stats.opens, 100000);
      expect(stats.scrollMillis, 86400000);
      expect(stats.scrollMinutes, 1440);
      expect(stats.reels, 99999);
      expect(stats.posts, 50000);
      expect(stats.tasksDone, 10000);
    });

    test('empty factory initializes zeroed stats for given dayKey', () {
      final stats = DailyStats.empty('2026-12-01');

      expect(stats.dayKey, '2026-12-01');
      expect(stats.opens, 0);
      expect(stats.scrollMillis, 0);
      expect(stats.reels, 0);
      expect(stats.posts, 0);
      expect(stats.tasksDone, 0);
    });
  });
}
