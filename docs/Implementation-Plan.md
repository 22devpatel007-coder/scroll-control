# Instagram Scroll Guard — Implementation Plan

Based on updated `mvp.md` / `prd.md` (post-Accessibility-Service removal).

---

## Phase 0 — Project Setup

1. Install Flutter SDK (stable channel), Android Studio, Android SDK (min API 26 / target latest stable, e.g. API 34).
2. `flutter create --org com.yourcompany --platforms=android instagram_scroll_guard`
3. Open `android/` in Android Studio once to let Gradle sync.
4. Set `minSdkVersion 26` in `android/app/build.gradle` (UsageStatsManager reliability, WorkManager requirements).
5. Init git repo, add `.gitignore` (Flutter default + `local.properties`, `*.jks`).

---

## Phase 1 — Project Structure

```
lib/
  main.dart
  app.dart
  core/
    theme/            # black+red theme constants
    channels/          # MethodChannel wrappers
  features/
    permissions/        # permission screen + checks
    dashboard/           # dashboard screen + state
    block/               # block screen
  models/
    session_state.dart
    cooldown_state.dart

android/app/src/main/kotlin/.../
  MainActivity.kt
  service/
    MonitorForegroundService.kt   # polling + rule engine
    OverlayService.kt              # block screen window
    WatchdogWorker.kt              # WorkManager restart
  data/
    PrefsRepository.kt             # SharedPreferences wrapper
  channel/
    MethodChannelHandler.kt
```

Key libraries:
- Flutter: `shared_preferences` (read-only mirror for dashboard display), no state-management framework needed (Provider or just `ValueNotifier` — MVP is simple).
- Kotlin: no third-party libs required — `UsageStatsManager`, `WindowManager`, `WorkManager` (androidx.work), `SharedPreferences` are all AOSP/Jetpack.

---

## Phase 2 — Permissions Screen (Flutter + Kotlin)

1. Kotlin: MethodChannel handlers to check/request each permission:
   - Usage Access → `Settings.ACTION_USAGE_ACCESS_SETTINGS`
   - Overlay → `Settings.ACTION_MANAGE_OVERLAY_PERMISSION`
   - Battery optimization → `Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`
   - Notifications → `ActivityCompat.requestPermissions` (API 33+)
2. Flutter: Permission screen UI (black/red/white), one row per permission with live-checked status + "Enable" button.
3. "Continue" enabled only when all required permissions are granted.
4. Re-check permissions on app resume (user may grant then return).

---

## Phase 3 — Core Native Services

1. `PrefsRepository.kt`: get/set session state, cooldown end (`elapsedRealtime`), today's usage total, last-reset date.
2. `MonitorForegroundService.kt`:
   - `START_STICKY` foreground service with persistent notification.
   - Loop every 1s: `UsageEvents.queryEvents()`, detect `com.instagram.android` resume/pause.
   - Apply 15s grace period before counting a session.
   - On Instagram close: evaluate cooldown rules (8-10min/10-20min/20min hard stop), write cooldown state.
   - On Instagram resume during active cooldown: trigger `OverlayService`.
   - Check permission validity each tick → fail closed if revoked.
3. `OverlayService.kt`: `TYPE_APPLICATION_OVERLAY` window, renders block screen (native View or a small Flutter overlay — see note below), countdown timer.
4. `WatchdogWorker.kt`: WorkManager periodic (~15min) job to restart foreground service if not running.

**Note:** Block screen can be a lightweight native Kotlin view (fastest, most reliable) instead of a Flutter overlay, since it needs zero animation and must be bulletproof — recommend native.

---

## Phase 4 — Method Channel Contract

Define one `MethodChannel` (e.g. `com.yourcompany.scrollguard/monitor`):
- Flutter → Kotlin: `checkPermission(type)`, `requestPermission(type)`, `startMonitoring()`, `getDashboardState()`
- Kotlin → Flutter (via `EventChannel` or periodic polling from Dashboard): session duration, today's usage, cooldown status/remaining time, monitoring status

---

## Phase 5 — Dashboard Screen (Flutter)

1. Poll native state every 1-2s via MethodChannel (simple `Timer.periodic`, no need for EventChannel complexity in MVP).
2. Render 4 cards: Monitoring Status, Today's Usage, Current Session, Cooldown Status — black bg, red cards, white text, per theme.
3. No graphs/settings/navigation — single static page per PRD.

---

## Phase 6 — Block Screen

1. Native overlay view (Phase 3) OR full-screen Flutter route launched via a "bring to front" trick — native is simpler and more reliable for "must appear over Instagram, no way to dismiss."
2. Display: Instagram Locked / Session Limit Reached / Used X min / Cooldown Y min / live countdown.
3. No back button handling (intercept back press, consume it, do nothing).

---

## Phase 7 — Resilience & Edge Cases

1. Test service survival: app swipe-away, device lock/unlock, Doze mode, OEM battery killer (Samsung/Xiaomi) — document what breaks.
2. Test cooldown across device reboot (service should resume from persisted `elapsedRealtime` — note: `elapsedRealtime` resets on reboot, so store cooldown as `remainingMillis` + a reboot-safe recompute, or fall back to wall-clock only for reboot-survival while still using elapsedRealtime for date-change immunity during normal operation. **Decide and document this tradeoff explicitly before Phase 7 sign-off.**)
3. Test permission revocation mid-session → fail-closed screen.
4. Test date/time change during active cooldown.

---

## Phase 8 — QA & Polish

1. Manual test matrix: all 4 session-length rules (short/8-10/10-20/20+ min).
2. Battery usage profiling (Android Studio Profiler) — confirm 1s polling foreground service impact is acceptable.
3. Verify black/red/white theme consistency across all 3 screens.
4. Verify no crashes on permission-denied edge paths.

---

## Phase 9 — Release Prep

1. App icon, app name finalization.
2. Play Store listing: **write Accessibility justification N/A** (not used) — avoids that review friction entirely, one of the reasons it was dropped.
3. Privacy policy page (required by Play Store even with "no data collection" — state clearly no data leaves device).
4. Build signed release APK/AAB, test on 2-3 real devices (ideally including one Samsung or Xiaomi to observe OEM battery-kill behavior firsthand).
5. Submit for review.

---

## Open Decisions to Confirm Before Coding Starts

- Reboot-survival strategy for cooldown timer (elapsedRealtime resets on reboot — see Phase 7).
- Native vs Flutter-based block screen rendering (recommended: native).
- Exact foreground-service notification text/icon (required by Android, not specified in MVP/PRD).

---

## Phase 10 — Focus Tasks

Replaces mindless Instagram scrolling with user-defined productive focus tasks.

1. **Native Data Layer & Pure Logic:**
   - `Todo.kt`: Immutable task model (`id`, `title`, `priority`, `dueDate`, `isDone`, `createdAt`).
   - `TodoLogic.kt`: Input validation (1..100 trimmed title, priority 0..2) and sorting algorithms (overdue first, priority High > Medium > Low, creation time). Pure Kotlin, covered by unit tests (`TodoLogicTest.kt`).
   - `TodoRepository.kt`: Synchronized SharedPreferences storage (`feedlock_todos`, `todos_json`), 200 task limit, past due date rejection.

2. **Native Reminders & Alarms:**
   - `TodoScheduler.kt`: Exact alarm scheduling via `AlarmManager.setExactAndAllowWhileIdle` (`RTC_WAKEUP`), fallback to `setAndAllowWhileIdle` when exact alarms permission is not granted.
   - `TodoAlarmReceiver.kt`: BroadcastReceiver posting notifications on channel `todo_reminders`.
   - `TodoBootReceiver.kt`: Automatically reschedules alarms on boot, package update, time/timezone changes, and exact alarm permission grant.

3. **MethodChannel & Permission Integration:**
   - `MethodChannelHandler.kt`: Added `getTodos`, `addTodo`, `updateTodo`, `deleteTodo`, `setTodoDone`. Typed `TodoException` mapped to `PlatformException`.
   - `PermissionManager.kt`: Added optional `exact_alarm` permission check & request. Excluded from `allGranted()` gating.

4. **Flutter UI & Channels:**
   - `TodoItem` & `TodoPriority`: Typed Dart model mirroring native state.
   - `TodoChannel`: Singleton MethodChannel wrapper with `mapError` error translation.
   - `TodoScreen`: Task list with strike-through completion, priority chips, red overdue indicators, swipe-to-delete, FAB.
   - `TodoEditSheet`: Bottom sheet with 100-character title validation, SegmentedButton priority, date/time pickers, double-submit protection.
   - `DashboardScreen`: Added "Focus Tasks" OutlinedButton.
   - `PermissionScreen`: Added 5th optional row for Exact Alarms; gating on 4 required permissions unchanged.

5. **Native Overlay "Work" View:**
   - `OverlayService.kt`: Added "Work" button to countdown view.
   - Embedded `workView` with vertical LinearLayout, ScrollView, sorted task rows, and "Back" button.
   - "Done" button per row marks task complete in `TodoRepository`, cancels alarm, and re-renders view.
   - Hardware back button continues to be intercepted and consumed (no exit to Instagram).


---

## Phase 11 — Focus Tasks v2 (Description, Notification Actions, Delete, Extras)

Enhances Focus Tasks with task descriptions, interactive notification actions, quick cleanup, and deep-link navigation.

1. **Native Data Layer (Description & Cleanup):**
   - `Todo.kt`: Added `description` field (default `""`). Serialized to and deserialized from JSON (`optString("description", "")`).
   - `TodoLogic.kt`: Added `validateDescription(raw: String?)` enforcing trimmed plain text <= 500 characters, throwing `INVALID_DESC`.
   - `TodoRepository.kt`: `add()` and `update()` validate and store description. Updating with absent description retains existing value. Added `@Synchronized clearDone()` returning removed IDs.
   - Unit tests: Added coverage in `TodoLogicTest.kt`.

2. **Native Notifications & Actions:**
   - `TodoAlarmReceiver.kt`: `BigTextStyle` notification (displays description if non-blank else title), lock-screen privacy (`VISIBILITY_PRIVATE` + generic public version `setPublicVersion`), unique data URIs (`feedlock://todo/<id>/...`) and request codes for each `PendingIntent`.
   - Three notification actions: **Done** (`ACTION_DONE`), **Snooze 10 min** (`ACTION_SNOOZE`), **Details** (activity launch to `MainActivity` with `todo_id`).
   - `TodoActionReceiver.kt`: Non-exported broadcast receiver handling Done (sets done, cancels alarm & notification) and Snooze 10 min (reschedules for `now + 10 min`, cancels notification). Validates ID format (`[A-Za-z0-9-]{1,64}`).
   - `TodoScheduler.kt`: Added `cancelNotification(context, id)`. Notification canceled on task deletion, completion, snooze, and clear.

3. **MethodChannel & Launch-ID Handoff:**
   - `MethodChannelHandler.kt`: Added `clearDoneTodos` and `getLaunchTodoId`. Extended `addTodo` and `updateTodo` with description. Added notification cancellation on `deleteTodo` and `setTodoDone(true)`.
   - `MainActivity.kt`: `pendingLaunchTodoId` stored from `onCreate` and `onNewIntent` (validated ID), consumed once by `getLaunchTodoId`. Calls `setIntent(intent)`.

4. **Flutter UI & Channels:**
   - `todo_item.dart` & `todo_channel.dart`: Support for `description`, `clearDoneTodos()`, `getLaunchTodoId()`, and error mapping for `INVALID_DESC`.
   - `todo_edit_sheet.dart`: Multiline description input (max 500 chars, minLines 2, maxLines 4).
   - `todo_screen.dart`: Row displays ellipsized description under title; trailing `IconButton` delete with confirmation dialog; app bar action to "Clear done" completed tasks; 2-second periodic polling while resumed to reflect notification actions; opens edit sheet when launched via notification task ID.
   - `home_shell.dart`: Consumes `getLaunchTodoId()` on launch or resume, switches to Tasks tab, and passes ID to `TodoScreen` to open edit sheet.

5. **Overlay Service:**
   - `OverlayService.kt`: `renderTasks()` displays single-line dimmed description if non-blank. "Done" button also cancels posted notifications.
