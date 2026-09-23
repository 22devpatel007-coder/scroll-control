# Feedlock — Full Session Summary

**Project:** Android app (Flutter + Kotlin), monitors Instagram usage, enforces cooldown blocks after usage thresholds. No login/database/cloud/Accessibility Service. Black/red/white theme. Package: `com.devpatel.feedlock`.

---

## Previous chats (done)
- Reviewed mvp.md/prd.md, fixed key risks: dropped Accessibility Service, elapsedRealtime-based cooldown, fail-closed permission handling, OEM battery-kill docs, 15s grace period
- Wrote final mvp.md, prd.md, 9-phase Implementation-Plan.md
- **Phase 0+1**: project setup, minSdkVersion 26, folder structure
- **Phase 2**: PermissionManager.kt, MethodChannelHandler.kt, MainActivity.kt, permission screen UI
- **Phase 3**: PrefsRepository.kt (reboot-survival via boot marker + wall-clock recompute), MonitorForegroundService.kt, OverlayService.kt, WatchdogWorker.kt, AndroidManifest.xml
- **Phase 4/5**: Dashboard screen built end-to-end (dashboard_state.dart, monitor_channel.dart, dashboard_screen.dart, app.dart, main.dart)
- **Phase 6**: Block screen — verified complete, added `stopOverlay()` called in `onInstagramClosed()`

---

## This chat — completed work

### Bug hunt & fixes (Phase 7 prep)
1. **Channel name mismatch** — `monitor_channel.dart` had stale `com.yourcompany.scrollguard/monitor`, fixed to `com.devpatel.feedlock/monitor`. Added missing `checkAllPermissions()` wrapper.
2. **Runtime permission re-check gap** — `_RootGate` never re-checked permissions after startup. Fixed: `dashboard_screen.dart` now polls `checkAllPermissions()` each cycle; `app.dart` reroutes to PermissionScreen via `onPermissionsLost` callback.
3. **`permission_channel.dart`** — checked, already correct, no fix needed.

### Phase 7 — Permission revocation mid-session (major fix, 3 rounds)
- **Bug 1:** `handlePermissionRevoked()` in `MonitorForegroundService.kt` gated on stale `isInstagramForeground` flag — couldn't detect Instagram opening once Usage Access was gone. **Fixed:** now launches overlay unconditionally on revocation.
- **Bug 2:** `OverlayService` would immediately `stopSelf()` every tick since `isCooldownActive()` was false during permission revocation (not a cooldown scenario) — overlay never actually appeared. **Fixed:** added `EXTRA_REASON`/`REASON_PERMISSION_REVOKED` intent extra; `OverlayService` shows a static "Permission required" message and stays up, bypassing the cooldown check.
- **Bug 3:** No teardown on recovery — overlay would stay stuck forever after permissions re-granted. **Fixed:** added `wasPermissionRevoked` flag in `MonitorForegroundService`; `tick()` calls `stopOverlay()` once when permissions become valid again.
- All three fixes verified applied correctly by re-checking the pasted files.

### Build errors fixed (getting `flutter run` working)
1. **Gradle file lock (`mergeDebugAssets`)** — Windows lock from stuck Gradle daemon. Fixed via `gradlew --stop` + `flutter clean`.
2. **Missing WorkManager dependency** — `build.gradle.kts` had no `dependencies {}` block at all. Added `androidx.work:work-runtime-ktx` and `androidx.core:core-ktx`.
3. **Type mismatch cascade** — `MethodChannelHandler` constructor and `PermissionManager.request()` both typed their activity param as `androidx.activity.ComponentActivity`, but `MainActivity` (via `FlutterActivity`) is a plain `android.app.Activity`, not a `ComponentActivity`. Fixed both to accept `Activity` (neither actually used any `ComponentActivity`-specific API — was an overly strict leftover type).
4. App **successfully launched** on physical device (SM A155F), all 4 permissions granted by user.

### Current unresolved issue (live, in progress)
- **Dashboard shows "Monitoring disabled"** after granting permissions — root cause not yet found. Was about to check via:
  ```
  adb logcat | findstr /I "feedlock AndroidRuntime"
  ```
  Waiting on that logcat output to diagnose (likely: `startMonitoring()` never called/failed silently, service crashed on start, or `isServiceRunning()` check itself is broken).

---

## Remaining work

### Immediate blocker
- **Diagnose "Monitoring disabled"** via logcat output — next action needed from you.

### Phase 7 (manual device tests, not yet run)
1. ⬜ Date/time change during active cooldown
2. ⬜ App swipe-away → service restart via `START_STICKY`
3. ⬜ Permission revocation live test (the fix just made) — revoke Usage Access/Overlay while monitoring, confirm overlay appears, re-grant, confirm overlay disappears automatically
4. ⬜ OEM overlay-focus behavior (Xiaomi/Samsung) — optional, device-dependent, can be documented as untested limitation if unavailable

### Phase 8 — QA & polish (not started)
- Manual test matrix: all 4 session-length rules
- Battery profiling (Android Studio Profiler)
- Theme consistency check across all 3 screens
- Permission-denied crash path testing

### Phase 9 — Release prep (not started)
- App icon/name finalization
- Play Store listing (Accessibility justification: N/A)
- Privacy policy page
- Signed release APK/AAB
- Real-device testing incl. one OEM device
- **Flagged for later:** `foregroundServiceType="dataSync"` in manifest is a semantic mismatch (service does usage monitoring, not data sync) — may cause Play Store review friction or Android 15+ runtime restrictions; revisit at this phase.