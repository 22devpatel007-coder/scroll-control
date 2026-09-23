# Feedlock

Feedlock is an Android application that helps users control compulsive Instagram scrolling by monitoring active session time and enforcing cooldown periods once defined usage thresholds are reached.

The application was built as a focused, single-purpose tool: detect Instagram usage in real time, apply session-based rules, and block re-entry during a cooldown window, all without a login system, a backend, or any form of remote data collection.

---

## Problem

Most screen-time tools rely on daily aggregate limits or accessibility-based interventions that are either easy to dismiss or trigger platform review friction due to over-broad permission use. Feedlock takes a narrower, more reliable approach: it tracks individual Instagram sessions in near real time and escalates enforcement based on how long a single session runs, rather than relying on end-of-day totals that arrive too late to change behavior.

---

## Core Functionality

- Detects when Instagram enters and leaves the foreground using `UsageEvents`, polled once per second (not the bucketed, delayed `queryUsageStats` API).
- Tracks session duration per continuous use, including short interruptions (for example, briefly checking another app) through a configurable resume window, so a session is not artificially split by momentary app switches.
- Applies escalating cooldown rules based on session length:
  - 8 to 10 minutes: 20-minute cooldown
  - 10 to 20 minutes: 30-minute cooldown
  - 20 minutes (hard stop): immediate block, 30-minute cooldown
- Displays a full-screen, non-dismissible overlay when Instagram is blocked, with a live countdown and no skip, unlock, or close option.
- Sends a one-time local notification when a session crosses the 10-minute mark, giving the user a natural point to disengage before a cooldown is triggered.
- Fails closed: if a required permission is revoked while monitoring is active, the application immediately treats Instagram as blocked and returns the user to the permission screen rather than allowing unrestricted access.
- Persists cooldown state across device reboots and is resilient to manual date or time changes, since cooldown expiry is computed using the device's monotonic clock rather than wall-clock time.

---

## Design Decisions

**No Accessibility Service.** Time-based session tracking does not require it, and its use is one of the most common causes of Play Store review rejection when the declared purpose does not match a narrow, accessibility-specific use case. Feedlock relies exclusively on `UsageStatsManager` and a full-screen overlay window, both of which are standard, narrowly scoped Android APIs.

**No backend, no login, no analytics.** All state is stored locally on the device using SharedPreferences. Nothing leaves the device. This was a deliberate scope decision to keep the privacy surface minimal and the review process simple.

**Session pause and resume window.** Early testing showed that a strict "session ends the instant Instagram leaves the foreground" model produced false resets: briefly checking the dashboard mid-scroll, for example, would split one long session into two short ones, neither of which crossed a cooldown threshold. The session lifecycle was redesigned so that closing Instagram pauses the session rather than ending it; if Instagram is reopened within a short window, the original session resumes with its original start time intact. If the window expires without reopening, the session is finalized and cooldown rules are evaluated normally.

---

## Tech Stack

**Frontend**
Flutter, used for the permission, dashboard, and block screen UI.

**Native Android Layer**
Kotlin, responsible for all usage detection, session and cooldown logic, the overlay window, and background service resilience.

**Communication**
A single Flutter MethodChannel bridges UI state and native monitoring logic.

**Android Components**
- `UsageStatsManager` (via `UsageEvents`, polled from a foreground service)
- Foreground Service (`START_STICKY`), for continuous monitoring
- `TYPE_APPLICATION_OVERLAY` window, for the block screen
- WorkManager, as a periodic watchdog that restarts the foreground service if the operating system terminates it
- SharedPreferences, for all local state persistence

---

## Required Permissions

| Permission | Purpose |
|---|---|
| Usage Access | Detect whether Instagram is currently in the foreground |
| Display Over Other Apps | Render the block screen above Instagram |
| Ignore Battery Optimization | Keep background monitoring active |
| Notifications | Show the persistent monitoring notification and the 10-minute session alert |

All permissions are requested through standard Android settings screens on first launch. The application does not proceed to the dashboard until required permissions are granted, and continuously re-validates them while monitoring is active.

---

## Project Structure

```
lib/
  main.dart
  app.dart
  core/
    theme/                        Black, red, and white theme constants
    channels/                     MethodChannel wrapper (Flutter to Kotlin)
  features/
    permissions/                  Permission screen and status checks
    dashboard/                    Dashboard screen and state polling
    block/                        Block screen
  models/
    dashboard_state.dart

android/app/src/main/kotlin/com/devpatel/feedlock/
  MainActivity.kt
  service/
    MonitorForegroundService.kt   Polling loop, session tracking, rule engine
    OverlayService.kt             Block screen window
    WatchdogWorker.kt             WorkManager-based service restart
  data/
    PrefsRepository.kt            Local persistence layer
  channel/
    MethodChannelHandler.kt       MethodChannel request handling
    PermissionManager.kt          Permission status checks and requests
```

---

## Getting Started

**Prerequisites**
- Flutter SDK (stable channel)
- Android Studio with Android SDK, minimum API 26

**Setup**
```
git clone <repository-url>
cd feedlock
flutter pub get
```

**Run in debug mode**
```
flutter run
```

**Build a release APK**
```
flutter build apk --release
```

The application must be installed and run independently of a development machine to observe true background persistence; debug sessions tethered to `flutter run` are terminated when the debug connection is closed.

---

## Known Limitations

- Aggressive OEM battery management (notably on Samsung and Xiaomi devices) may terminate the background service beyond what the standard Android battery optimization exemption prevents. This requires manual, device-specific whitelisting by the user and cannot be fully guaranteed from within the application.
- Uninstalling and reinstalling the application clears all local state, including any active cooldown, since no server-side persistence exists by design.
- A user who disables permissions and changes the system date within the same narrow window, before the next monitoring tick runs, could theoretically shorten a cooldown recomputed after a device reboot. This is a documented, narrow edge case and is not addressed in the current version.

---

## Current Status

Core monitoring, session tracking with pause and resume handling, cooldown enforcement, the block screen overlay, the dashboard, and permission revocation handling are implemented and verified on a physical device. Manual resilience testing (service survival across app termination, device reboot, and permission changes) and release preparation are in progress.

---

## License

Not yet determined.