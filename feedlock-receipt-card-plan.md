# Feedlock: Receipt Share Card Plan

Implement exactly this. Do not ask for permission or confirmation. Do not add features.

## 0. Rules
- Branch: `feature/sharing-card` (existing). Run `git branch --show-current`. If different and `git status --porcelain` is empty, run `git switch feature/sharing-card`. If the tree is dirty or the branch does not exist, stop and report.
- Never create a branch. Never commit, push, pull, merge, rebase, reset, restore, stash, clean, or `checkout`.
- No file deletion outside your own edits, no `adb`, `flutter clean`, admin or system commands.
- No new dependencies, permissions, network calls, assets, or Gradle changes.
- Do not change monitoring, cooldown, overlays, tasks, projects, reminders, ideas, limits, or streak logic.
- Never erase or rewrite stored stats. Never log or show task or project names.
- Allowed commands: the git commands above, `git diff`, and section 6.

## 1. Read first
- `lib/features/share/` (all files)
- `lib/models/share_data.dart`, `lib/models/share_card.dart`
- `lib/core/channels/share_channel.dart`, `lib/core/theme/app_theme.dart`
- Kotlin `data/ShareCardLogic.kt`, `data/ShareCardRepository.kt`, `data/StatsLogic.kt`, `data/StatsRepository.kt`
- `channel/MethodChannelHandler.kt` (share section only)
- Existing share tests in `test/` and `android/app/src/test/`

Keep existing names, style, and channel methods (`getShareCard`, `shareImage`).

## 2. Data (Kotlin)
Windows are unchanged and exclude today: daily = 1, weekly = 7, monthly = 30 completed days.

| Field | Rule |
|---|---|
| `spentMinutes` (nullable int) | Sum of Instagram time of recorded days in the window, in whole minutes (convert from the stored unit). Null if no recorded day. |
| `savedMinutes` (nullable int) | `max(0, current daily goal (read-only from LimitsRepository) x recorded days in window - spentMinutes)`. Null only if there is no recorded day in the window. |
| `tasksDone` | Existing value for the period |
| `stepsDone`, `stepsTotal` | Existing active-project counts (not per period) |
| level | Existing `best_level` logic |

- Missing days are never zero-filled.
- `share_baseline` is still written once, as now.
- Do not remove existing payload fields.
- Parse `spentMinutes` in `share_data.dart`; missing or null is valid.

## 3. Card UI (`share_card.dart`)
Fixed 270 x 480, radius 24, background `0D0D0F`. Use `AppTheme` tokens only. No gradients or shadows. Text ignores system font scale.

Remove from the card: towers, mountain, streak pill, focus-day counts, old hero, old CTA button.

Token mapping: paper = `textPrimary`, ink = `textOnLight`, soft ink = `barMuted`, dashed lines = `textSecondary`, numbers in boxes = `success`, footer second line = `textSecondary`.

Layout, top to bottom:
1. Header, height 56: "Feedlock" centered, 15, w600, `textPrimary`.
2. Receipt, height 360, horizontal margin 24, paper fill, zigzag bottom edge (tooth width about 14, depth 9) drawn with `CustomPainter` or `CustomClipper`. Content padding 16 horizontal, 14 vertical, centered:
   - Period: "Yesterday" / "This week" / "This month", 14, w600
   - Dashed line
   - "Time saved", 12
   - Saved value, 39, w600, tabular figures (if negative, show `0m`; if no recorded day, show `"No data"`)
   - `"under my daily goal"`, 10, soft ink
   - "And I completed", 11, soft ink
   - Two boxes, height 60, gap 10, radius 10, ink fill: tasks count ("task" / "tasks") and `stepsDone/stepsTotal` ("project steps"). Value 22 `success`, label 10 `textPrimary`. If `stepsTotal` is 0, show only the tasks box at full width.
   - Dashed line
   - Row "Time on Instagram" / spent value, 12
   - Row "Level" / "<number> <name>", 12
   - Dashed line
   - "Less scrolling. More building.", 13, w600
3. Footer, remaining 64, centered, 11: "Feedlock locks Instagram" (`textPrimary`), "when you scroll too long." (`textSecondary`).

Time format: under 60 -> `45m`; otherwise `3h 20m` (`3h 0m` for exact hours). Zero spent -> `0m`.

Empty states:
- `savedMinutes` null (no recorded day in window): show `"No data"` in place of the value.
- `spentMinutes` null: show "No data".
- Keep the current rule for when no card is available (fresh install).

No overflow with: `999h 59m`, 4-digit task count, `20/20` steps. Use `FittedBox(fit: BoxFit.scaleDown)` on values.

## 4. Animation (preview only)
- On open and on period change, reveal the receipt top to bottom over 1600 ms, using `AnimationController` and a clip.
- If `MediaQuery.disableAnimations` is true, show it complete.
- The exported PNG must always be the complete card: disable Share until the animation is completed.
- Dispose the controller.

## 5. Share screen and compatibility
- Keep the Daily / Weekly / Monthly selector (default Weekly), loading and error states, 1080 x 1920 export, PNG limit, and FileProvider unchanged.
- `week_card.dart` and `share_week_screen.dart` must still compile.

## 6. Tests and checks
Add or update tests:
- Kotlin: spent sum with missing days; saved from current daily goal x recorded days in window - spentMinutes (clamped to 0 if negative, null if no recorded day in window) for 1/7/30.
- Flutter: parsing with and without new fields; `"No data"` when no recorded day; `"0m"` when negative/zero; `"under my daily goal"` caption; no project; time format; long values without overflow.

Run, and fix failures caused by this change:
```powershell
flutter analyze
flutter test
.\android\gradlew.bat -p android testDebugUnitTest
flutter build apk --debug
```

Then update the share card text in `conext.md`, `architture.md`, and `strture.md` where those files exist in the repo.

## 7. Report
List changed files, check results, and anything not done. Leave all changes uncommitted.
