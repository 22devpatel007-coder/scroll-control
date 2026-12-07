FIX TASK: remove silent empty fallback in stats_channel.dart. Follow code-rule.md. Minimal changes. No git writes.

Scope: lib/core/channels/stats_channel.dart, test/channel_fallbacks_test.dart, lib/core/channels/monitor_channel.dart (doc comment only).

1. stats_channel.dart getDailyStats: if result == null, throw StatsChannelException('getDailyStats failed: null response'). A valid empty list [] must still return [].
2. monitor_channel.dart: fix the doc comment to say com.devpatel.feedlock/monitor. No code change.
3. Tests: getDailyStats null throws StatsChannelException; valid [] returns []; Dashboard shows "Couldn't load your usage. Pull down to try again." when getDailyStats returns null.
4. Do not touch Kotlin, models, theme, or other files. If needed, say "I am stuck".

Run: flutter analyze, flutter test, .\android\gradlew.bat -p android testDebugUnitTest, flutter build apk --debug.
Report: files changed, behavior change, results, deviations.