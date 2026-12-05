# Feedlock: Staged Scroll Limits Plan

Second plan for the coding agent. It builds on `feedlock-stats-pause-plan.md`, which is already being implemented. Do not edit that plan or redo its work. Follow `code-rule.md`, `architecture.md`, and `conext.md`.

## Goal

Replace "scroll forever" with staged friction on Reels and feed posts:

1. Nudge at 70 percent of the daily limit.
2. Soft limit screen at 100 percent, with a useful alternative.
3. Hard lock after that, where completing a task earns a few more items.
4. Redesigned Dashboard: progress ring, streak, time saved.

## Locked decisions

- Limits are **per day**, per surface (Reels and Posts), reset at local midnight. Defaults: Reels 10, Posts 30. Range 0 to 200.
- `N = 0` means Freeze: locked as soon as the surface is detected. This covers both "freeze completely" and "allow N then freeze" with one model.
- Effective limit today = base N + grace items + earned items.
- Grace: "Give me 3 more reels" once per day per surface. Setting can turn it off.
- Earn: completing a task from the lock card gives +3 items. Max 2 earned unlocks per day per surface. A task earns only once (by task id), and only if the task was created at least 10 minutes before it was completed.
- Daily goal for the Dashboard ring: scroll minutes, default 60, range 10 to 600.
- Priority when several overlays could show: cooldown block > scroll lock > pause screen > nudge.
- Fail open: if detection fails, Accessibility disconnects, or bounds are unknown, show no lock. Home and the Instagram tabs are never blocked.
- Counts only. Never read or log Instagram content or task text.

## Global rules (every phase)

- Additive first. New files for new logic. Existing files get small hooks only (under 15 lines each), wrapped in try/catch so a failure never breaks monitoring, cooldown, pause, reminders, or the block overlay.
- Do not change session rules (15s, 90s), cooldown rules, reboot recovery, permission fail-closed behavior, task sorting, or existing channel method names.
- No backend, network, or new dependencies. No emoji in UI text. Sentence case, plain wording.
- Before editing an existing file, read it fully. If it differs from what this plan assumes, stop and report.
- Each phase ends with: build passes, `flutter analyze`, `flutter test`, `.\android\gradlew.bat -p android testDebugUnitTest`, then one commit. Do not continue if anything fails.
- Fix failures at the root cause with the smallest change.

## Phase order

```
P0 preflight -> P1 settings and ledger -> P2 stage engine -> P3 overlay UI -> P4 Flutter settings and Dashboard -> P5 hardening
```

---

## Phase 0: Preflight (no code changes)

1. Confirm the first plan is merged through Phase 5: `StatsRepository`, `InstagramAccessibilityService`, `InstagramScreenDetector`, settings storage, `stats_card.dart`.
2. Read those files plus `MethodChannelHandler.kt`, `TodoRepository.kt`, `Todo.kt`, `OverlayService.kt`, `dashboard_screen.dart`.
3. Note: how the detector reports the current surface (Reels, Feed, Unknown) and when it increments counts; whether it detects the reel viewer itself (not only the Reels tab), because reels also open from Search, profiles, and DMs. If it only detects the tab, fix the detector first. Also note whether `Todo` has `createdAt`; the stats retention constant.
4. Create branch `feature/scroll-limits`, run all tests as baseline.

Exit: baseline green, findings noted. If a prerequisite is missing, stop and report.

---

## Phase 1: Limit settings and ledger (native, new files)

New files:
- `data/LimitSettings.kt`: data class plus validation and defaults.
- `data/LimitsLogic.kt`: pure functions, no Android types.
- `data/LimitsRepository.kt`: own SharedPreferences file `feedlock_limits` (settings and per-day ledger). Do not touch `feedlock_prefs`, `feedlock_todos`, or `feedlock_stats`.
- Unit tests for settings validation and `LimitsLogic`.

Settings (per surface): `mode` (OFF or STAGED), `limit`, `graceEnabled`, `earnEnabled`. Global: `dailyGoalMinutes`.

Ledger per day and surface: `graceUsed` (0 or 1), `earnedUnlocks` (0 to 2), `earnedTaskIds` (set, pruned with the day).

`LimitsLogic.evaluate(count, effectiveLimit)` returns `NORMAL`, `NUDGE`, `SOFT`, or `HARD`:
- `NUDGE` from `ceil(0.7 * limit)` up to the limit, only when limit is 3 or more.
- `SOFT` the first time the count reaches the limit. `HARD` after the soft screen is dismissed or grace is used up.
- `limit = 0` returns `HARD` immediately.

Edge cases to handle and test:
- Limit changed mid-day: re-evaluate from the current count. Count above a lowered limit goes straight to `HARD`.
- Day key uses `max(lastSeenDay, today)` so moving the clock backwards cannot reset limits. Moving it forward resets (known limitation, document it).
- Midnight, timezone change, DST: new day starts a fresh ledger.
- Corrupted JSON: reset to defaults, never crash. Clamp all numbers. Prune ledger to 7 days.
- Thread safety: synchronized writes, `apply()`.

Exit: unit tests pass. No existing file changed.

---

## Phase 2: Stage engine and hooks

New file: `service/LimitEnforcer.kt` (state machine, pure logic separated for unit tests).

Inputs: surface changed (Reels, Feed, Unknown), item counted (from the existing detector), cooldown state, settings, ledger. Output: what to show (none, nudge, soft, hard) for the current surface.

Timing rule: when the count reaches the limit, the last allowed item stays visible for 5 seconds, then the soft screen appears. If the user scrolls first, it appears at once. For `limit = 0` it appears immediately.

Hooks (small, wrapped in try/catch):
- `InstagramAccessibilityService.kt`: call `enforcer.onSurfaceChanged(surface)` and `enforcer.onItemCounted(surface)` next to the existing counting calls. Use the in-memory count for latency, not the flushed value.

Edge cases:
- Reels and Feed have independent counts, limits, and ledgers. Inline reels inside the feed count as feed items only if the detector says Feed.
- Surface is decided by what is on screen, not by which tab is open. The full-screen reel viewer (vertical pager) is REELS wherever it was opened from: Reels tab, Search or Explore, a profile Reels tab, or a reel shared in DMs. Thumbnail grids, search results, DM text, and profiles are Unknown and never locked. While Reels are hard-locked, tapping a reel in a grid opens the viewer and the lock shows again at once.
- Service restart mid-day: rebuild state from persisted counts and ledger.
- Cooldown starts: remove any scroll overlay at once. After cooldown ends, re-evaluate.
- Day rollover while locked: release and re-evaluate with the new day.
- Scrolling back to an already counted item must not count again (already handled by the detector).

Exit: state machine unit tests cover every stage transition, grace, earn, midnight, limit change, and N = 0.

---

## Phase 3: Overlay UI (inside the Accessibility service)

New file: `service/LimitOverlayController.kt`, owned by `InstagramAccessibilityService`.

Use `TYPE_ACCESSIBILITY_OVERLAY` windows created from the service context. Benefits: no extra permission, lifecycle tied to the service (disconnect removes it, which gives fail-open), and it can call `performGlobalAction` directly. Verify on a real device that touches are intercepted.

Layout: cover only the scroll area. Bounds come from the scroll container's `getBoundsInScreen`. If bounds are unavailable, fall back to the area between the top bar and the bottom tab bar using window insets. If neither works, show nothing (fail open). Leave the bottom tabs and top bar uncovered. Recompute on rotation and window changes.

Stages (match the approved mockups):
- **Nudge:** a thin progress bar under the top bar plus a small banner near the bottom: "3 reels left today" and a "Task" button. The window covers only its own bounds so other touches pass through.
- **Soft:** progress ring (used of limit), "That is about N minutes" (today's Instagram scroll time from `StatsRepository`), buttons: "Do a 5 minute task", "Close Instagram" (home action), and "Give me 3 more reels (once a day)" when grace is available. "Do a 5 minute task" shows the top pending task (`TodoRepository`, sorted by `TodoLogic.sortPending`) with a Done button.
- **Hard:** "Reels locked until tomorrow" (or "Posts locked"), "Complete one task to earn 3 more reels", the top task with Done, and "Earned today: X of 2 allowed unlocks".

Rules:
- Done on the lock card marks the task done through `TodoRepository` and cancels its reminder, same as the block overlay does. It earns +3 only if all earn rules pass (setting on, daily cap, task not already used, task old enough). Otherwise show one plain line saying why no reels were earned.
- If there are no pending tasks, the Hard card shows "No tasks yet. Add one in Feedlock." and the lock stays.
- Once hard-locked on Reels, perform one Back action to exit the reel viewer and stop audio. Guard: only once per lock entry, only if Instagram is still the foreground package afterward, never more than once every 5 seconds.
- Task titles are plain text, truncated to 2 lines. No descriptions.
- Never show a lock over the cooldown block overlay.

Exit: manual device test of all three stages on Reels and Feed.

---

## Phase 4: Flutter settings and Dashboard redesign

Native (Kotlin owns the data):
- `MethodChannelHandler.kt`: add `getLimitSettings`, `setLimitSettings` (validate every field, return the existing error-code style), and `getInsights`. Add cases at the end. Do not change existing cases.
- New `data/InsightsLogic.kt` (pure, unit tested):
  - `todayMinutes` and `goalMinutes` for the ring.
  - `streakDays`: consecutive past days at or under goal, plus today if still under. Needs stats retention of 60 days, so raise the retention constant from the first plan (one-line change). Show "30+" style cap if needed.
  - `timeSavedMinutes` this week: baseline is the average scroll minutes of the first 3 tracked days; saved = sum over the week of `max(0, baseline - actual)`. If fewer than 3 days exist, return null and the UI shows "Collecting data".
  - Per surface: used and limit.

Flutter (new files):
- `lib/models/limit_settings.dart`, `lib/models/insights.dart`
- `lib/core/channels/limits_channel.dart`
- `lib/features/dashboard/insights_card.dart`: progress ring, streak, time saved, reels and posts used of limit.
- `lib/features/limits/limits_screen.dart`: per surface mode and limit (stepper, 0 to 200), grace on or off, earn on or off, daily goal.
- Edit only to wire in: `dashboard_screen.dart` (add the insights card in one place, reuse the existing polling, no second timer) and `home_shell.dart` or the Dashboard menu for opening the Limits screen.

UI rules: existing theme, simple wording, show actionable errors with the existing UI pattern. A value of 0 shows as "Freeze" with a short helper line. If Accessibility is off, the Limits screen shows the enable card from the first plan and the settings still save.

Exit: analyze and tests pass, model parsing tests added, Dashboard works with no data.

---

## Phase 5: Hardening and regression

Regression (all must still work):
- Sessions under 15s ignored, 90s resume, 20 and 30 minute cooldowns, 20 minute block, reboot recovery, permission revoked fail-closed.
- Block overlay countdown and Work view with top 3 and "Show more".
- Pause screen, stats, and counters from the first plan.
- Task reminders and notification actions, tasks without `description` load.
- Watchdog restarts monitoring.

New checks:
- Each stage on Reels and Feed, in both Freeze (N = 0) and Limit modes.
- Grace once per day, earn cap, same task never earns twice, fresh task does not earn.
- Midnight while locked, clock moved backwards, limit lowered mid-day, app restart mid-day, reboot.
- Instagram layout change (detector returns Unknown): no lock appears.
- Accessibility turned off mid-lock: overlay disappears.
- Rotation, split screen, picture in picture, keyboard open.
- Reels opened from Search or Explore, a profile, and a DM share: counted and locked the same as the Reels tab. Browsing the Search grid is not locked.
- Cooldown starting while a lock is showing.
- Home, recent apps, and tab switching always work while locked.

Known limitations to document:
- Disabling Accessibility or changing the device date forward removes the limit. Feedlock cannot prevent this.
- Counts are approximate and depend on Instagram's screen structure.
- OEM battery management can still stop background services.

Final tasks:
- Update `conext.md` and `architecture.md` with limits, stages, overlay controller, and new channel methods.
- Review the full diff: no content logged, no network calls, no existing behavior changed.
- Run all test commands and one release build.

Rollback: one commit per phase. Setting both surfaces to OFF disables all new enforcement without a code change.

## Files summary

| Phase | New files | Existing files edited (small hooks) |
|---|---|---|
| 1 | LimitSettings, LimitsLogic, LimitsRepository, tests | none |
| 2 | LimitEnforcer, tests | InstagramAccessibilityService |
| 3 | LimitOverlayController | InstagramAccessibilityService |
| 4 | InsightsLogic, limit_settings, insights, limits_channel, insights_card, limits_screen, tests | MethodChannelHandler, StatsRepository (retention constant), dashboard_screen, home_shell |
| 5 | none | conext.md, architecture.md |
