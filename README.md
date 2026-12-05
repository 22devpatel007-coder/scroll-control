# Feedlock

Feedlock is an Android app that helps users limit long Instagram sessions. It monitors Instagram use, applies cooldowns, and blocks Instagram with a native overlay. The app also includes a local Focus Tasks list with due-time reminders.

Feedlock uses Flutter for its screens and Kotlin for monitoring, task storage, reminders, and blocking. Data is stored on the device; there is no account or backend.

## Features

- Detects Instagram foreground activity with Android `UsageEvents`, polled by a foreground service.
- Tracks continuous sessions and resumes a session if Instagram is reopened within 90 seconds.
- Starts a 20-minute cooldown after a session of 8 to 10 minutes, or a 30-minute cooldown after a session of 10 to 20 minutes.
- Blocks Instagram immediately at 20 minutes and starts a 30-minute cooldown.
- Shows a native overlay during cooldown. Its Work view lists pending tasks and lets users mark them done.
- Provides a Dashboard and Focus Tasks screen.
- Supports task priorities, optional descriptions (up to 500 characters), due times, reminders, and notification actions for Done, Snooze 10 min, and Details.
- Keeps task and monitoring state in local Android SharedPreferences.

## Permissions

Four permissions are required to start monitoring: Usage Access, Display Over Other Apps, Ignore Battery Optimization, and Notifications. Exact Alarms is optional; reminders use inexact alarms if exact-alarm access is unavailable.

## Architecture

```mermaid
flowchart TD
    UI["Flutter UI<br/>Dashboard, Tasks, Permissions"] --> Channel["MethodChannel<br/>com.devpatel.feedlock/monitor"]
    Channel --> Native["Kotlin application layer"]
    Native --> Monitor["Monitoring service and cooldown logic"]
    Native --> Tasks["Task storage and reminder receivers"]
    Native --> Overlay["Blocking overlay and Work view"]
    Monitor --> Android["Android APIs<br/>UsageEvents, services, alarms"]
    Tasks --> Storage["SharedPreferences"]
    Overlay --> Storage
```

## Requirements

- Flutter SDK compatible with the Dart constraint in `pubspec.yaml`
- Android Studio and Android SDK
- An Android device or emulator

## Run

```powershell
flutter pub get
flutter run
```

To build a release APK:

```powershell
flutter build apk --release
```

Grant the required permissions on the device to enable monitoring. Device-specific battery management can still stop background services; some devices may require manual battery settings changes.

## Tests

Run Flutter analysis and tests:

```powershell
flutter analyze
flutter test
```

Run Android unit tests from the repository root:

```powershell
.\android\gradlew.bat -p android testDebugUnitTest
```

## Documentation

See [docs/](docs/) for the product requirements, implementation notes, and project structure.
