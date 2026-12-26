# Feedlock: Quick Idea Capture and Reminders

## 0. Prompt (paste into Antigravity)

> Read claude/feedlock-quick-capture-plan.md fully, then code-rule.md, conext.md, architture.md, strture.md and design-tokens.md. You are the main agent. Implement the plan exactly as written, with 4 sub-agents in parallel. Do not redesign, add features or make your own decisions. Do not ask me for permission. Do not commit or push.

## 1. Safety rules (every agent)

1. Edit and run safe commands only inside the project folder. Only Flutter and Gradle may write caches outside it.
2. No git commit, push, pull, merge, rebase, reset, restore, stash, clean or `checkout -- <file>`.
3. No delete commands, admin, system or registry commands, global installs, `adb` or `flutter clean`.
4. No new dependencies, network access, accessibility service, exact alarms or Gradle changes.
5. Never log idea or project text.
6. Read a file fully before editing it. Never guess a name or signature.
7. In existing files only add code. No renaming, refactoring or reformatting.
8. **Design is locked.** Do not change any existing screen, color, font, spacing or layout. The only visible change to an existing screen is one gear icon (section 5).
9. If code differs from this plan and you cannot proceed safely, write "I am stuck: <reason>" and continue other items.

## 2. Preconditions (main agent; stop if one fails)

1. `ProjectRepository.kt`, `ProjectLogic.kt`, `project_channel.dart` and the Projects screens exist and work.
2. The redesign (tabs Home, Projects, Tasks and `project_detail_screen.dart`) is in place.
3. `git status` is clean. If not, stop and ask the user to commit.
4. Run `git checkout -b feature/quick-capture`.
5. Record the baseline: `flutter analyze`, `flutter test`, `.\android\gradlew.bat -p android testDebugUnitTest`.

## 3. Behaviour

### 3.1 Capture notification
- Channel `idea_capture`, importance LOW. Ongoing, only alert once, visibility private.
- Title "Got an idea?". One RemoteInput action "Add idea", hint "Type idea title".
- On reply: trim. Ignore if empty. Create a project with status Idea through the existing `ProjectRepository` save path. Do not change the active project or any other project.
- Text over 100 characters: title = first 100, understanding = full text cut to 2000.
- Then repost the same notification with text "Saved: <title>" and action "Add another".
- At 50 projects: "Project limit reached". On storage error: "Could not save. Open Feedlock." Never overwrite unreadable data.
- Every reply must end with a repost, so the spinner never stays.
- Repost on app start and reboot if enabled. Cancel when switched off.

### 3.2 Reminders
- Channel `idea_reminder`, importance DEFAULT. Visibility private.
- 1 to 5 times per day, unique, stored as minutes of day. Default 600, 840, 1200. Added slots default to 1020 and 1320; if taken, use the next free hour.
- An idea needs details when: status is not Done, understanding is blank and steps are empty.
- Show one notification for one such idea. Rotate: the next one after `lastReminderId`, oldest first. If none, show nothing.
- Title = idea title, text "No details yet". Tap or "Add details" opens that project's detail screen. "Later" cancels it and fires once more after 60 minutes.
- Use `AlarmManager.setAndAllowWhileIdle` with `RTC_WAKEUP`. After a slot fires, schedule its next day.
- Reschedule all on app start, settings save, boot, app update, time change and time zone change.

### 3.3 Settings defaults
`captureEnabled = false`, `remindersEnabled = false`. Request notification permission only when the user turns a switch on, using the existing permission code.

## 4. Frozen contract

### 4.1 Storage
SharedPreferences `feedlock_ideas`: `capture_enabled`, `reminders_enabled`, `times_json`, `last_reminder_id`.

### 4.2 Channel `com.devpatel.feedlock/monitor` (add only)

| Method | Arguments | Returns |
|---|---|---|
| `getIdeaSettings` | none | `{captureEnabled, remindersEnabled, times:[int], notificationsAllowed, nextReminderAt: long or null}` |
| `saveIdeaSettings` | `captureEnabled, remindersEnabled, times:[int]` | same as above |
| `sendTestIdeaNotification` | none | bool |
| `consumeLaunchIdea` | none | project id or null |

Errors: `INVALID_ARG`, `STORAGE`. No exception text.
`notificationsAllowed` is false if app notifications or either idea channel is blocked.

### 4.3 Notifications and intents
- Use `notify(tag, id)` with tags `idea_capture`, `idea_reminder`, `idea_test`, id 1, so existing IDs cannot collide.
- All intents are explicit. Give each a unique data URI (`feedlock://idea/reply`, `/reminder/<slot>`, `/snooze`, `/open/<projectId>`).
- All PendingIntents are immutable **except the reply action**, which must be `FLAG_MUTABLE` on Android 12+ or direct reply fails.

### 4.4 Names
Kotlin, new folder `com/devpatel/feedlock/ideas/`:
- `IdeaLogic.kt` (pure): `validateTimes`, `nextTriggerMillis(now, minutes)`, `needsDetails(project)`, `pickIdea(projects, lastId)`, `titleAndDetails(text)`.
- `IdeaSettingsRepository.kt`
- `IdeaNotifier.kt`: channels, capture, reminder, test, cancel.
- `IdeaScheduler.kt`: `scheduleAll`, `scheduleSlot`, `snooze`, `cancelAll`.
- `IdeaReplyReceiver.kt`, `IdeaAlarmReceiver.kt`, `IdeaBootReceiver.kt`

Dart:
- `lib/models/idea_settings.dart`: `IdeaSettings`
- `lib/core/channels/idea_channel.dart`: `IdeaChannel` with the 4 methods
- `lib/features/ideas/idea_settings_screen.dart`: `IdeaSettingsScreen()`

### 4.5 Manifest (only allowed change)
- Add the 3 receivers, all `android:exported="false"`.
- `IdeaBootReceiver` filters: `BOOT_COMPLETED`, `MY_PACKAGE_REPLACED`, `TIME_SET`, `TIMEZONE_CHANGED`.
- Add `POST_NOTIFICATIONS` or `RECEIVE_BOOT_COMPLETED` only if missing.

## 5. Settings screen

Opened by a gear icon button (48 dp, tooltip "Idea settings") in the Projects tab header. Back button. Use only `AppTheme` tokens and the existing card and sheet styles.

1. Warning banner, only when `notificationsAllowed` is false: "Notifications are blocked", button "Fix". Recheck on resume.
2. Switch "Capture notification", helper "Type ideas from the notification shade".
3. Switch "Remind me", helper "Only for ideas without details".
4. Only when reminders are on:
   - "Times per day" stepper, 1 to 5, helper "Next: <time>".
   - One row per time, opens `showTimePicker`. Reject duplicates with "Time already added". Keep rows sorted.
5. Secondary button "Send test notification".

Handle loading, failure and saving states. No clipping at font scale 1.3. No emoji.

## 6. Agents

Main agent first creates compiling stubs for every file in 4.4 with final signatures, then starts all 4.

| Agent | Owns only | Work |
|---|---|---|
| 1 Data | `ideas/IdeaLogic.kt`, `ideas/IdeaSettingsRepository.kt`, `IdeaLogicTest.kt` | Rules, storage, tests: times, next day rollover, rotation, long title |
| 2 Android | `ideas/IdeaNotifier.kt`, `ideas/IdeaScheduler.kt`, 3 receivers, `AndroidManifest.xml` | Sections 3.1, 3.2, 4.3, 4.5. Receivers that do disk work use `goAsync()` |
| 3 Bridge | `MethodChannelHandler.kt`, `MainActivity.kt`, `idea_settings.dart`, `idea_channel.dart`, `test/idea_channel_test.dart` | Section 4.2. Launch idea: same pattern as the existing launch task, validate the id, consume once, also handle `onNewIntent` |
| 4 UI | `lib/features/ideas/*`, `home_shell.dart`, `projects_screen.dart`, `test/idea_settings_screen_test.dart` | Section 5. In `home_shell.dart` open the launch idea the same way as the launch task |

Sub-agents edit only their files, never wait for each other, never run builds or tests. On app start, `MainActivity` reposts capture and calls `scheduleAll` if enabled.

## 7. Integrate and verify (main agent)

1. Review every diff against section 1.
2. Run `flutter analyze`, `flutter test`, `.\android\gradlew.bat -p android testDebugUnitTest`, `flutter build apk --debug`.
3. Fix root causes with small changes. Never edit or delete old tests to pass. After 3 failures on one error, write "I am stuck" with the error.
4. Confirm with `git status` that only planned files changed.
5. Update `conext.md`, `architture.md`, `strture.md`.
6. Report files changed, results against the baseline and skipped items.

## 8. Manual check (user)

- Switch capture on, add an idea with the app closed; it appears in Projects.
- Reply with a very long text.
- Set a reminder 2 minutes ahead (it may arrive late). Try "Add details" and "Later".
- Add details; no more reminders for that idea.
- Reboot; capture notification and reminders return.
- Block notifications; the warning and "Fix" work.
- Old features: task reminders and their Done and Snooze, cooldown block, pause screen, Limits, stats.
