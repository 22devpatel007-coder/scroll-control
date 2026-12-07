import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/core/theme/app_theme.dart';
import 'package:feedlock/core/widgets/app_chip.dart';
import 'package:feedlock/core/widgets/goal_ring.dart';
import 'package:feedlock/core/widgets/usage_bar_chart.dart';

void main() {
  group('AppChip', () {
    testWidgets('renders label with matching text and border colors',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const Scaffold(
            body: AppChip(
              label: 'High',
              color: AppTheme.dangerText,
            ),
          ),
        ),
      );

      final text = tester.widget<Text>(find.text('High'));
      expect(text.style?.color, AppTheme.dangerText);

      final container = tester.widget<Container>(find.byType(Container));
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.color, Colors.transparent);
      expect(decoration.border?.top.color, AppTheme.dangerText);
    });

    testWidgets('supports separate borderColor for Low priority',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const Scaffold(
            body: AppChip(
              label: 'Low',
              color: AppTheme.textSecondary,
              borderColor: AppTheme.mutedFill,
            ),
          ),
        ),
      );

      final text = tester.widget<Text>(find.text('Low'));
      expect(text.style?.color, AppTheme.textSecondary);

      final container = tester.widget<Container>(find.byType(Container));
      final decoration = container.decoration as BoxDecoration;
      expect(decoration.border?.top.color, AppTheme.mutedFill);
    });
  });

  group('UsageBarChart', () {
    test('chart height math gives max bar 56 and zero bar 2', () {
      expect(UsageBarChart.computeBarHeight(60, 60), 56.0);
      expect(UsageBarChart.computeBarHeight(30, 60), 28.0);
      expect(UsageBarChart.computeBarHeight(0, 60), 2.0);
      expect(UsageBarChart.computeBarHeight(0, 0), 2.0);
    });

    testWidgets('renders 7 days with semantics summary', (tester) async {
      final days = List.generate(
        7,
        (i) => DayUsage(
          date: DateTime(2026, 12, 1 + i),
          minutes: i * 10,
          opens: i,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: Scaffold(
            body: UsageBarChart(days: days),
          ),
        ),
      );

      expect(
        find.bySemanticsLabel(RegExp('Scroll minutes per day, last 7 days:')),
        findsOneWidget,
      );
    });
  });

  group('GoalRing', () {
    testWidgets('clamps progress below 0 and above 1', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.theme,
          home: const Scaffold(
            body: Column(
              children: [
                GoalRing(progress: -0.5, over: false),
                GoalRing(progress: 1.8, over: true),
              ],
            ),
          ),
        ),
      );

      final rings = tester.widgetList<GoalRing>(find.byType(GoalRing)).toList();
      expect(rings[0].clampedProgress, 0.0);
      expect(rings[1].clampedProgress, 1.0);
    });
  });
}
