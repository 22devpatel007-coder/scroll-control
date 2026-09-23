# Instagram Scroll Guard - MVP

## Goal

Build a simple Android application that helps users stop infinite scrolling on Instagram.

The application monitors Instagram usage, tracks session duration, and automatically blocks Instagram when usage exceeds predefined limits.

No login system.

No database.

No onboarding flow.

No animations.

No loading screen.

Simple Black + Red theme.

---

# Tech Stack

## Frontend

* Flutter

## Native Android

* Kotlin

## Required Android Components

* UsageStatsManager (via `UsageEvents`, polled every 1s by the foreground service — NOT `queryUsageStats`, which is bucketed and laggy)
* Foreground Service (detection + polling + watchdog restart via WorkManager)
* Overlay Window Service (`TYPE_APPLICATION_OVERLAY`, draws block screen independent of any accessibility API)
* Method Channels (Flutter ↔ Kotlin)

Note: Accessibility Service is intentionally excluded. It is not needed for time-based session/cooldown rules, and its use is a common Play Store rejection trigger when the declared purpose doesn't match "narrow, accessibility-specific" use cases.

---

# Required Permissions

When the application opens for the first time, show only the permission screen.

User must manually enable all permissions.

The application should redirect users to Android settings pages similar to how Instagram, Snapchat, WhatsApp, and other applications request permissions.

Required permissions:

### Usage Access

Used to detect whether Instagram is currently open, via polled `UsageEvents`.

### Display Over Other Apps

Used to show the block screen over Instagram.

### Ignore Battery Optimization

Used to keep monitoring active in the background.

### Notification Permission

Optional but requested during setup.

---

# Application Screens

## 1. Permission Screen

Displayed on first launch.

Purpose:

* Explain required permissions.
* Redirect users to settings pages.
* Verify permissions are enabled.

Layout:

* App Name
* Permission List
* Enable Buttons
* Continue Button

Theme:

* Black background
* Red accents
* White text

---

## 2. Dashboard

Main screen after permissions are granted.

Display:

### Monitoring Status

Example:

Monitoring Active

### Today's Instagram Usage

Example:

42 Minutes

### Current Session Time

Example:

7 Minutes

### Cooldown Status

Example:

No Cooldown

or

Blocked For 18 Minutes

### Protection Status

Example:

Running

Theme:

* Black background
* Red cards
* White text

---

## 3. Block Screen

Displayed when Instagram is blocked.

Must appear over Instagram.

Display:

Instagram Locked

Session Limit Reached

Used:
20 Minutes

Cooldown:
30 Minutes

Remaining:
29:12

No close button.

No skip button.

No unlock button.

Only countdown timer.

Theme:

* Black background
* Red highlights
* White text

---

# Monitoring Logic

The application continuously monitors Instagram.

Instagram Package:

com.instagram.android

---

# Session Rules

## Rule 1

User opens Instagram.

Session timer starts.

Grace period: sessions under 15 seconds do not count (avoids false triggers from accidental taps/notification previews).

---

## Rule 2

If Instagram usage is between 8 and 10 minutes and the user closes Instagram:

Cooldown = 20 Minutes

Instagram becomes blocked.

User cannot open Instagram during cooldown.

---

## Rule 3

If Instagram usage is between 10 and 20 minutes and the user closes Instagram:

Cooldown = 30 Minutes

Instagram becomes blocked.

User cannot open Instagram during cooldown.

---

## Rule 4

If usage reaches 20 minutes:

Immediately stop the session.

Show block screen.

Cooldown = 30 Minutes

Instagram becomes blocked instantly even if the user keeps Instagram open.

---

# Cooldown Logic

During cooldown:

* Instagram cannot be used.
* If Instagram is opened, immediately show the block screen.
* Countdown must continue in the background.

After cooldown expires:

* Instagram becomes available again.
* User can start a new session.

Cooldown expiry is computed with `SystemClock.elapsedRealtime()`, not wall-clock time, so changing the device date/time cannot bypass it.

---

# Permission Revocation Handling

If Usage Access or Overlay permission is revoked while the app is running, the app immediately returns to the Permission Screen and treats Instagram as blocked until permissions are re-granted (fails closed, not open).

---

# Service Resilience

* Foreground service runs with `START_STICKY`.
* A `WorkManager` periodic job (~15 min, Android's minimum interval) acts as a watchdog to restart the foreground service if the OS or OEM kills it.
* Known limitation: aggressive OEM battery managers (Samsung, Xiaomi, Oppo, etc.) may still kill background services beyond what stock "Ignore Battery Optimization" prevents. This requires manual OEM-specific whitelisting by the user and cannot be fully guaranteed in-app.

---

# Known Evasion Paths (Accepted for MVP)

* Uninstalling and reinstalling the app clears cooldown state (no server-side state, per privacy requirements). Not solved in MVP; documented as an accepted limitation.
* Disabling permissions mid-cooldown is caught by the Permission Revocation Handling above but relies on the polling loop noticing within ~1s.

---

# Dashboard Data

Show:

* Monitoring Status
* Today's Instagram Usage
* Current Session Duration
* Cooldown Duration
* Remaining Cooldown Time

No graphs.

No analytics.

No reports.

No achievements.

No streaks.

---

# Design Rules

Theme:

Background:
Black

Primary Color:
Red

Text:
White

Style:

* Minimal
* Fast
* No animations
* No splash screen
* No loading screen
* No unnecessary settings

---

# MVP Scope

Included:

* Permission setup
* Instagram monitoring
* Session timer
* Cooldown system
* Instagram blocking
* Block screen
* Dashboard

Excluded:

* Login
* Registration
* Database
* Cloud Sync
* Ads
* Payments
* User Accounts
* Statistics Pages
* Multiple Social Media Apps
* Animations
* Onboarding Flow

The MVP focuses only on Instagram monitoring and blocking based on session duration and cooldown rules.