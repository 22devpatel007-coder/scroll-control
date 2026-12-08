# Feedlock

Feedlock is an Android app that helps reduce infinite Instagram reel scrolling. It tracks Instagram use, locks Instagram with a cooldown after long sessions, and shows your pending tasks on the lock screen so you work instead of scroll.

Feedlock uses Flutter for its screens and Kotlin for monitoring, task storage, reminders, and overlays. All data stays on the device. There is no account, backend, or cloud sync.

## Screenshots

<table>
  <tr>
    <td><img src="screenshots/lock-screen.jpg" width="170" alt="Lock screen" /></td>
    <td><img src="screenshots/pause-screen.jpg" width="170" alt="Pause screen" /></td>
    <td><img src="screenshots/dashboard.jpg" width="170" alt="Dashboard top" /></td>
    <td><img src="screenshots/dashboard-2.jpg" width="170" alt="Dashboard history and tasks" /></td>
    <td><img src="screenshots/tasks.jpg" width="170" alt="Tasks" /></td>
  </tr>
</table>

## Features

- Detects Instagram foreground activity with Android `UsageEvents`, polled every second by a foreground service.
- Ignores sessions shorter than 15 seconds and resumes a session if Instagram is reopened within 90 seconds.
- Starts a cooldown after long sessions (see the rules below).
- Shows a native lock screen during cooldown with a countdown and your pending tasks, which you can mark done there.
- Shows a 10-second pause screen with your top pending task when you open Instagram (can be turned off).
- Dashboard with time on Instagram today, opens, daily goal progress, streak, and the last 7 days.
- Tasks with priority, optional description (up to 500 characters), due time, reminders, and notification actions: Done, Snooze 10 min, Details.
- Stores everything in local Android SharedPreferences.

## Cooldown rules

```mermaid
flowchart TD
    A["Instagram session ends"] --> B{"Session length"}
    B -->|"Under 15 seconds"| C["Ignored"]
    B -->|"15 seconds to under 8 minutes"| D["No cooldown"]
    B -->|"8 to under 10 minutes"| E["20-minute cooldown"]
    B -->|"10 to under 20 minutes"| F["30-minute cooldown"]
    G["Session reaches 20 minutes"] --> H["Instagram blocked immediately<br/>30-minute cooldown"]
    E --> I["Lock screen with countdown and tasks"]
    F --> I
    H --> I
```

## Permissions

Four permissions are required to start monitoring: Usage Access, Display Over Other Apps, Ignore Battery Optimization, and Notifications. Exact Alarms is optional. Reminders use inexact alarms if exact-alarm access is unavailable.

## Architecture

```mermaid
flowchart TD
    UI["Flutter UI<br/>Dashboard, Tasks, Limits, Permissions"] --> Channel["MethodChannel<br/>com.devpatel.feedlock/monitor"]
    Channel --> Native["Kotlin application layer"]
    Native --> Monitor["Monitoring service and cooldown logic"]
    Native --> Tasks["Task storage and reminder receivers"]
    Native --> Overlay["Lock and pause overlays"]
    Monitor --> Android["Android APIs<br/>UsageEvents, services, alarms"]
    Tasks --> Storage["SharedPreferences"]
    Overlay --> Storage
```

## Setup

### Requirements

- Flutter SDK compatible with the Dart constraint in `pubspec.yaml`
- Android Studio and Android SDK
- An Android device (recommended) or emulator, with Instagram installed
- USB debugging enabled on the device

### Steps

1. Clone the repository:

```powershell
git clone https://github.com/22devpatel007-coder/scroll-control.git
cd feedlock
```

2. Check your Flutter setup:

```powershell
flutter doctor
```

3. Install dependencies:

```powershell
flutter pub get
```

4. Connect your device and run:

```powershell
flutter run
```

5. On first launch, grant the four required permissions from the Permission screen. Monitoring starts after all are granted.

To build a release APK:

```powershell
flutter build apk --release
```

Some devices stop background services with battery management. If monitoring stops, turn off battery optimization for Feedlock in system settings.

## Tests

```powershell
flutter analyze
flutter test
```

Android unit tests, from the repository root:

```powershell
.\android\gradlew.bat -p android testDebugUnitTest
```

Overlay, alarm, notification action, and background service behavior need manual testing on a device.
