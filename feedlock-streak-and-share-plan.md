# Feedlock: Streak Fix, then Daily, Weekly and Monthly Share Cards

## 0. Prompt (paste into Antigravity)

> Read claude/feedlock-streak-and-share-plan.md fully, then code-rule.md, conext.md, architture.md, strture.md and design-tokens.md. You are the main agent. Do Phase A yourself and make it pass, then do Phase B with 4 sub-agents in parallel. Follow the plan exactly. Do not redesign or add features. Do not ask me for permission. Do not commit or push.

## 1. Safety rules (every agent)

1. Edit and run safe commands only inside the project folder. Only Flutter and Gradle may write caches outside it.
2. No git commit, push, pull, merge, rebase, reset, restore, stash, clean or `checkout -- <file>`. No delete, admin or system commands, `adb` or `flutter clean`.
3. No new dependencies, permissions, network access, accessibility service or Gradle changes.
4. Read a file fully before editing it. Never guess a name or signature.
5. Existing screens, design, monitoring, cooldown, overlays, tasks and projects must not change except as written here.
6. Stored stats must stay readable. Only add optional fields. Never erase history.
7. Never log task or project text.
8. If code differs from this plan and you cannot proceed safely, write "I am stuck: <reason>" and continue other items.

Before starting: `git status` must be clean (else stop). Run `git checkout -b fix/streak-share`. Record the baseline: `flutter analyze`, `flutter test`, `.\android\gradlew.bat -p android testDebugUnitTest`.

## 2. Phase A: streak fix (main agent only)

1. Read `InsightsLogic.kt`, `StatsLogic.kt`, `StatsRepository.kt`, `MonitorForegroundService.kt`, their tests and every place that shows the streak.
2. Write the root cause in the report before editing.
3. Add a failing test that reproduces a large streak with no usage.
4. Correct rule:
   - A focus day is a past day with a stored record showing Feedlock was monitoring and Instagram use at or below the goal.
   - A day with no record is not a focus day.
   - Never count days before the first record.
   - One missed or over-goal day in any 7 consecutive days is a rest day: it does not break the streak and does not add to it. A second one breaks it.
   - Today does not add to the streak until it ends.
5. If a day with monitoring on and no Instagram use writes no record, add an optional `monitored` flag, written once per day by the monitor service. Old records stay valid: a record without the flag counts as monitored.
6. Time saved must use recorded days only.
7. Unit tests: no history, one day, gap, one rest day, two misses, over goal, date change, old stored JSON.
8. All checks pass before Phase B.

## 3. Phase B: share cards

### 3.1 Entry
"Share progress" secondary button on the Usage screen. It opens a preview screen with a Daily / Weekly / Monthly selector (default Weekly) and a "Share" button. Nothing is shared automatically.

### 3.2 Periods (completed days only; today is excluded)

| Period | Range | Art |
|---|---|---|
| Daily | yesterday | one tower |
| Weekly | last 7 days | seven towers with day initials |
| Monthly | last 30 days | mountain climb: 30 dots, one per day, flag at the summit |

### 3.3 Data (real values only)

- `baseline`: daily average use of the first 7 recorded days. Store it once in `feedlock_stats/share_baseline` so pruning cannot change it.
- `saved`: sum of `baseline - used` over recorded days in the period.
- Saved hero is used only when 14 recorded days exist and `saved > 0`. Otherwise: weekly and monthly show "<n> focus days"; daily shows yesterday's Instagram minutes.

| Period | Headline (saved hero) | Headline (otherwise) | Hero caption | Bottom button text |
|---|---|---|---|---|
| Daily | Yesterday I chose me. | Building my focus. | won back yesterday / on Instagram yesterday | Can you match it? |
| Weekly | Instagram lost. I won. | Building my focus. | back in my life this week / this week | Beat my streak. Try Feedlock |
| Monthly | I reached the summit. | I am climbing. | won back this month / this month | Start your climb on Feedlock |

"I reached the summit." also requires 20 or more focus days; else use "I am climbing."

Stats row:

| Period | Left | Middle | Right |
|---|---|---|---|
| Daily | tasks done yesterday | active project done/total | level |
| Weekly | tasks done in 7 days | active project done/total | level |
| Monthly | focus days out of 30 | tasks done in 30 days | level |

- Hide the project item if there is no active project or it has no steps.
- Streak pill: Phase A streak.
- Level: points = 3 x focus days + tasks done (retained stats) + active project done steps. level = 1 + points / 10. Store the highest level in `feedlock_stats/best_level`. Name: 1 Starter, 2-3 Focused, 4+ Builder.
- No task or project names on any card.
- No record in the period: show "No data for this period yet" and do not render the card or Share button.
- Monthly with fewer than 30 recorded days: missing days are empty dots; caption "focus days" uses recorded days only.

### 3.4 Design (card 270 x 480 logical, exported 1080 x 1920)

Use `AppTheme` tokens only. Expected values: `background` #0D0D0F, `surface` #18181B, `divider` #26262B, `success` #3DD68C, `textPrimary` #F4F4F5, `textSecondary` #A1A1A6, `textOnLight` #0D0D0F.

| Part | Token |
|---|---|
| Card background | `background` |
| Streak pill, mountain | `surface` |
| Tower body, ground line, mountain path | `divider` |
| Tower windows, focus-day dots, summit flag | `success` |
| Missed or empty dots | `background` fill, `textSecondary` outline |
| Main text | `textPrimary` |
| Captions | `textSecondary` |
| Bottom button | `textPrimary` fill, `textOnLight` text, radius 14 |

- No red, amber, yellow or other colors. Card radius 24. No shadows or gradients.
- Top: "Feedlock" left, streak pill right ("<n> days").
- Center: headline, hero number (50), caption. Art, then stats row, then button.
- Tower height = `max(reference - used, 0)` scaled to the tallest with a small minimum; reference = baseline, else goal. No record = empty slot.
- Card text ignores system font scale; preview controls follow it.

### 3.5 Sharing
- Flutter renders the card with `RepaintBoundary` to PNG.
- Channel `com.devpatel.feedlock/monitor`, add only:
  - `getShareCard({period: daily|weekly|monthly})` returns `{streak, savedMinutes?, usedMinutes?, focusDays, days:[{used?, focus}], reference, tasksDone, stepsDone?, stepsTotal?, level}`
  - `shareImage({bytes})` returns true
- Errors: `INVALID_ARG` (bad period, empty, not PNG, over 5 MB), `SHARE_FAILED`, `STORAGE`.
- Kotlin writes `cacheDir/share/feedlock_card.png` (overwrite) and opens an `ACTION_SEND` chooser, `image/png`, with read URI permission.
- Manifest: one `FileProvider` (`${applicationId}.share`, `exported=false`, `grantUriPermissions=true`) with `res/xml/share_paths.xml` exposing only `cache/share/`. Reuse an existing provider if present.

## 4. Agents (Phase B)

Main agent first creates compiling stubs with final signatures.

| Agent | Owns only |
|---|---|
| 1 Logic | `data/ShareCardLogic.kt`, `data/ShareCardRepository.kt` (reads existing repositories; stores `best_level`, `share_baseline`), `ShareCardLogicTest.kt` |
| 2 Android | `share/ImageSharer.kt`, `MethodChannelHandler.kt`, `AndroidManifest.xml`, `res/xml/share_paths.xml` |
| 3 Flutter UI | `lib/features/share/share_screen.dart`, `lib/features/share/share_card.dart` |
| 4 Bridge and tests | `lib/models/share_data.dart`, `lib/core/channels/share_channel.dart`, the one button in `usage_screen.dart`, `test/share_test.dart` |

Sub-agents edit only their files, never wait for each other and never run builds.

Tests: each period, no data, under 14 days, negative saved, no active project, old stored JSON, bad image bytes.

## 5. Verify (main agent)

Run all checks and `flutter build apk --debug`. Fix root causes; never remove old tests. After 3 failures on one error, write "I am stuck". Update `architture.md`, `strture.md`, `conext.md`. Report root cause, files changed and results against baseline.

## 6. Manual check (user)

- Fresh install: streak is 0, no card is shown.
- Upgrade over the current app: history stays, streak is believable.
- Share daily, weekly and monthly to an Instagram story; images are sharp and have no names.
- Old features: cooldown, pause screen, tasks, reminders, projects, Limits.
