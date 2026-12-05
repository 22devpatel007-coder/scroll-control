# Feedlock: Pause Screen, Daily Stats, Reel/Post Counters

Implementation plan for the coding agent. Follow `code-rule.md`, `architecture.md`, and `conext.md` at all times.

## Goal

1. Pause screen when Instagram opens: shows the top pending task, "Continue" unlocks after 10 seconds.
2. Daily stats on Dashboard: opens, scroll time, tasks done, reels, posts.
3. Reel and post counts using an optional AccessibilityService (counts only, never content).

## Global rules (apply to every phase)

- Additive first: add new files. Edit existing files only for small hooks (target: under 15 lines per file).
- Every hook into existing code is wrapped so a failure in the new feature can never break monitoring, cooldown, overlay, or reminders.
- Do not change: session rules (15s ignore, 90s resume), cooldown rules (20 and 30 min), reboot recovery, permission fail-closed behavior, task sorting, existing channel method names.
- No backend, no network, no new dependencies, no emoji in UI text.
- Never log or store task text, post text, usernames, or any Instagram content. Counts only.
- Before editing any existing file, read it fully. If it differs from what this plan assumes, stop and report instead of guessing.
- Each phase ends with: build passes, `flutter analyze`, `flutter test`, `.\android\gradlew.bat -p android testDebugUnitTest`, then one git commit. Do not start the next phase if anything fails.
- Fix failures at the root cause. Keep fixes small.

## Phase order and dependencies

```
P0 baseline
 |-- P1 stats storage -> P2 hooks -> P3 Dashboard stats -> P5 reel/post counters -> P6 hardening
 |-- P4 pause screen (independent, can run in parallel with P1-P3)
```

---

## Phase 0: Baseline (no code changes)

1. Create branch `feature/pause-stats`.
2. Read: `MonitorForegroundService.kt`, `PrefsRepository.kt`, `OverlayService.kt`, `MethodChannelHandler.kt`, `PermissionManager.kt`, `TodoRepository.kt`, `Todo.kt`, `AndroidManifest.xml`, `dashboard_screen.dart`, `monitor_channel.dart`.
3. Run all tests and note the result as the baseline.
4. Write down in the commit message or a note: does `Todo` have a completed timestamp? (Decides Phase 2 task counting.)

Exit: baseline tests green, findings noted.

---

## Phase 1: Stats storage (native, new files only)

New files:
- `data/StatsLogic.kt`: pure functions, no Android types.
- `data/StatsRepository.kt`: own SharedPreferences file `feedlock_stats` (do not touch `feedlock_prefs`).
- `android/app/src/test/kotlin/com/devpatel/feedlock/data/StatsLogicTest.kt`

Data model per local day (key `yyyy-MM-dd`): `opens`, `scrollMillis`, `reels`, `posts`, `tasksDone`. Stored as one JSON object under `stats_json`.

API (repository): `recordOpen()`, `recordSession(durationMs)`, `addReels(n)`, `addPosts(n)`, `recordTaskDone()`, `getDay(dayKey)`, `getRecent(days)`.

Edge cases to handle and unit test:
- Day rollover at midnight, timezone change, DST change: key uses local date at the time of recording.
- A session crossing midnight is attributed to the day it is recorded (document this).
- Negative or huge values: clamp (duration 0 to 24h, counts 0 to 100000).
- Corrupted or missing JSON: reset to empty, never crash.
- Retention: prune to the last 30 days on each write.
- Thread safety: synchronized writes, `apply()` for persistence.
- Old installs with no `feedlock_stats` file: works from empty.

Exit: unit tests pass. No existing file changed.

---

## Phase 2: Hook stats into existing flows (small edits)

Existing files touched (hooks only, each wrapped in try/catch):
- `MonitorForegroundService.kt`: when the existing logic confirms a counted session, call `recordOpen()` once and `recordSession(duration)` when it ends. Reuse existing 15s and 90s rules: a resume within 90s is not a new open. Do not add new timers.
- Tasks done: if `Todo` has a completed timestamp, derive the count from it (no edit). Otherwise add one hook in `TodoRepository.setDone` only on the pending to done transition. This covers overlay, notification, and channel paths together.

Edge cases:
- Service restarted by watchdog mid-session: must not double count the open.
- Marking an already-done task done again: no double count.
- Undoing a task (done to pending): do not decrement (keep it simple, note it).
- Stats write failure must never stop monitoring.

Exit: tests pass. Manual check: open Instagram for over 15s, close, confirm counts. Regression: cooldown still triggers at 8, 10, and 20 minutes.

---

## Phase 3: Dashboard stats (Flutter plus one channel method)

Native:
- `MethodChannelHandler.kt`: add one case `getDailyStats` (args: `days`, int 1 to 30, default 7). Returns a list of maps with the same keys as the model. Validate the argument. Do not rename or reorder existing cases.

Flutter (new files):
- `lib/models/daily_stats.dart`
- `lib/core/channels/stats_channel.dart` (wrapper, same error-code mapping style as other channels)
- `lib/features/dashboard/stats_card.dart`

Flutter edit: `dashboard_screen.dart`, add the card in one place only. Reuse the existing polling. Do not add a second timer.

UI: Today plus the last 7 days. Show opens, scroll time, tasks done. Reels and posts show "Not enabled" until Phase 5 is on. Show actionable errors with the existing UI pattern.

Edge cases: no data yet (show zeros), channel error (card shows a retry state, rest of Dashboard keeps working), large numbers, 12 and 24 hour independent formatting (show minutes only).

Exit: analyze and tests pass, model parsing test added, Dashboard loads with and without stats.

---

## Phase 4: Pause screen (independent)

New files:
- `service/PauseOverlayService.kt`: separate from `OverlayService.kt`, so the block overlay is not at risk. Copy the color constants locally rather than refactoring the old file.
- `data/SettingsRepository.kt` (or add to `feedlock_stats` file): key `pause_enabled`, default on.

Hook: `MonitorForegroundService.kt` starts the pause overlay on a fresh Instagram open.

Behavior:
- Show only on a fresh open (not a resume within 90s), not during an active cooldown (block overlay has priority), and only if at least one pending task exists. Otherwise do nothing.
- Content: top pending task from `TodoRepository` (already sorted by `TodoLogic.sortPending`), buttons "Do this task" and "Continue".
- "Continue" is disabled for 10 seconds, using `elapsedRealtime`, not wall clock.
- "Do this task": shows the task with Done. After Done, dismiss the pause and allow Instagram.
- Dismiss automatically if Instagram leaves the foreground.
- Dismiss immediately if a cooldown starts, then the block overlay takes over.
- Overlay permission missing: do not show the pause (it is not enforcement). The existing revoked-permission block flow is unchanged.
- Back button is consumed only while the 10 second wait runs. Never create a state with no exit after the wait.
- Idempotent start: a second start intent while showing does nothing. Use `START_NOT_STICKY`.
- Remove the view in `onDestroy`, handle `IllegalArgumentException` like `OverlayService`.
- After "Continue", do not show the pause again within the 90s resume window.
- All text from tasks is shown as plain text, truncated (title 2 lines, no description).

Settings: a simple on/off switch on the Dashboard, via new channel methods `getPauseEnabled` and `setPauseEnabled` (added at the end of the handler, existing cases untouched).

Exit: manual device test: open Instagram with and without tasks, with cooldown active, switch apps during the wait, reboot during pause, rotate screen.

---

## Phase 5: Reel and post counters (AccessibilityService)

Important design decisions:
- Accessibility is optional. Do NOT add it to the required permissions that gate monitoring, so existing users are never blocked. Counting is simply off until enabled.
- Counts only. Do not read node text or content descriptions.

New files:
- `service/InstagramAccessibilityService.kt`
- `service/InstagramScreenDetector.kt`: pure logic over a small snapshot interface (view ids, scroll indexes), unit testable.
- `res/xml/instagram_accessibility_config.xml`: `packageNames="com.instagram.android"` only, scroll and window events, `canRetrieveWindowContent` only if detection needs view ids, `notificationTimeout` about 300ms.
- `res/values/strings.xml` entry: plain user-facing description saying it only counts reels and posts and reads no content.

Existing files touched:
- `AndroidManifest.xml`: register the service with `android.permission.BIND_ACCESSIBILITY_SERVICE`, `exported="true"` (required for accessibility services), intent filter, meta-data.
- `PermissionManager.kt`: add one new function `isAccessibilityEnabled()`. Do not change existing checks.
- `MethodChannelHandler.kt`: add `isCountingEnabled` and `openAccessibilitySettings`.

Detection:
- View ids for the Reels viewer and the feed list change between Instagram versions. Do not guess. Inspect the real app on a device (Layout Inspector or `uiautomator dump`), then put the ids in ONE constants block in `InstagramScreenDetector.kt`.
- Reels: count when the reels pager changes to a new item. Posts: count when the feed list scrolls to a new item.
- Use item index changes from scroll events when available. Dedupe the same index, and add a minimum gap of about 700ms between counts to avoid double counting.
- Counts are approximate. Label them "approx" in the UI.

Performance and safety:
- Keep counts in memory and flush to `StatsRepository` every few seconds and on `onInterrupt` and `onUnbind`. Never write on every event.
- Do nothing when Instagram is not the active package.
- Wrap event handling in try/catch. A detector failure must never crash the service.
- No logging of any UI content.

Edge cases:
- Service disabled or killed by the system: counters stop, Dashboard shows "Not enabled".
- Instagram update changes ids: counts stay at zero. Dashboard should show a hint if Instagram time is high but counts are zero.
- Android 13 and later with a sideloaded build: the user may need App info, three dots, "Allow restricted settings" before Accessibility can be enabled. Show this hint in the enable flow.
- Split screen, picture in picture, dark mode: detector must not depend on them.
- Scrolling back up: do not count the same item twice.

Flutter: Dashboard card "Enable reel and post counting" that opens Accessibility settings, and shows counts once enabled.

Exit: unit tests for the detector, manual test on a real device with real Instagram, verify counts against a manual tally of about 20 reels and 20 posts (small error is acceptable).

---

## Phase 6: Hardening and regression

Regression checklist (all must still work):
- Sessions under 15s are ignored. Return within 90s resumes the session.
- 8 to under 10 min gives a 20 min cooldown. 10 to under 20 min gives 30 min. 20 min blocks for 30 min.
- Block overlay: countdown, Work view, top 3 tasks with "Show more", Done button.
- Cooldown survives reboot and is recomputed correctly.
- Permission revoked: block overlay appears (fail-closed). Re-granting removes it.
- Task reminders: Done, Snooze 10 min, Details from notification. Reminders after reboot.
- Task rules: title 100, description 500, cap 200, old tasks without `description` still load.
- Watchdog restarts monitoring.

New feature checks:
- Pause on and off, with and without tasks, during cooldown.
- Stats correct across midnight and after reboot.
- Accessibility off: app behaves exactly as before.
- Battery optimization and OEM background kill: note the known limitation.

Final tasks:
- Update `conext.md` and `architecture.md` with the new features and files.
- Review the full diff: confirm no existing behavior changed, no content logged, no network calls.
- Run the full test commands and one release build.

Rollback: each phase is its own commit. Revert the last commit to undo a phase. Pause can also be turned off with its setting, and counting is off unless Accessibility is enabled.

## Files summary

| Phase | New files | Existing files edited (small hooks) |
|---|---|---|
| 1 | StatsLogic, StatsRepository, tests | none |
| 2 | none | MonitorForegroundService, TodoRepository (only if needed) |
| 3 | daily_stats, stats_channel, stats_card | MethodChannelHandler, dashboard_screen |
| 4 | PauseOverlayService, settings storage | MonitorForegroundService, MethodChannelHandler, dashboard_screen, AndroidManifest |
| 5 | InstagramAccessibilityService, InstagramScreenDetector, accessibility config xml, strings | AndroidManifest, PermissionManager, MethodChannelHandler, dashboard_screen |
| 6 | none | conext.md, architecture.md |
