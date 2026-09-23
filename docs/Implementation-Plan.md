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