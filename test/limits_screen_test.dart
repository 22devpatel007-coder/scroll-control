import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feedlock/core/theme/app_theme.dart';
import 'package:feedlock/features/limits/limits_screen.dart';
import 'package:feedlock/models/limit_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.devpatel.feedlock/monitor');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  void mockLimitsChannel({
    required int initialMinutes,
    bool failSave = false,
  }) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getLimitSettings') {
        return {'dailyGoalMinutes': initialMinutes};
      }
      if (call.method == 'setLimitSettings') {
        if (failSave) {
          throw PlatformException(code: 'INTERNAL', message: 'boom');
        }
        return null;
      }
      return null;
    });
  }

  testWidgets('Save button is disabled when unchanged and enabled when changed',
      (tester) async {
    mockLimitsChannel(initialMinutes: 60);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const LimitsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final saveButton = find.widgetWithText(ElevatedButton, 'Save goal');
    expect(tester.widget<ElevatedButton>(saveButton).onPressed, isNull);

    await tester.tap(find.byTooltip('Increase goal'));
    await tester.pump();

    expect(find.text('65'), findsOneWidget);
    expect(tester.widget<ElevatedButton>(saveButton).onPressed, isNotNull);
  });

  testWidgets('Stepper respects min and max bounds', (tester) async {
    mockLimitsChannel(initialMinutes: LimitSettings.minDailyGoalMinutes);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const LimitsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final decButton = find.widgetWithIcon(IconButton, Icons.remove);
    final incButton = find.widgetWithIcon(IconButton, Icons.add);

    expect(tester.widget<IconButton>(decButton).onPressed, isNull);
    expect(tester.widget<IconButton>(incButton).onPressed, isNotNull);

    mockLimitsChannel(initialMinutes: LimitSettings.maxDailyGoalMinutes);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: LimitsScreen(key: UniqueKey()),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.widget<IconButton>(incButton).onPressed, isNull);
    expect(tester.widget<IconButton>(decButton).onPressed, isNotNull);
  });

  testWidgets('Shows plain error snackbar on failed save', (tester) async {
    mockLimitsChannel(initialMinutes: 60, failSave: true);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.theme,
        home: const LimitsScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Increase goal'));
    await tester.pump();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Save goal'));
    await tester.pumpAndSettle();

    expect(
      find.text("Couldn't save your goal. Please try again."),
      findsOneWidget,
    );
    expect(find.textContaining('boom'), findsNothing);
  });
}
