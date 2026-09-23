# Product Requirements Document (PRD)

## Product Name

Instagram Scroll Guard

---

# Product Overview

Instagram Scroll Guard is an Android application designed to reduce infinite scrolling behavior on Instagram.

The application monitors Instagram usage in real time, tracks session duration, and enforces cooldown periods when predefined usage limits are reached.

The goal is to interrupt continuous scrolling and encourage intentional usage without requiring user decisions at the moment of temptation.

The first version focuses exclusively on Instagram.

---

# Problem Statement

Users often open Instagram intending to spend only a few minutes but end up scrolling Reels and feeds for significantly longer periods.

Existing solutions usually rely on manual self-control, notifications, or daily app limits that can easily be ignored.

The product aims to create a stronger interruption mechanism by automatically blocking Instagram after specific usage thresholds.

---

# Product Goal

Help users reduce excessive Instagram usage by:

* Monitoring Instagram sessions.
* Tracking usage duration.
* Applying cooldown periods.
* Preventing immediate re-entry into Instagram.
* Creating a forced break between sessions.

---

# Success Criteria

A successful MVP should:

* Detect when Instagram is opened.
* Track active Instagram sessions.
* Apply cooldown periods based on usage rules.
* Prevent Instagram access during cooldown.
* Display a blocking screen when access is restricted.
* Continue monitoring reliably in the background.

---

# Target Users

Primary Users:

* Students
* Professionals
* Social media users
* Users attempting to reduce screen time
* Users struggling with infinite scrolling habits

---

# Platform

Android Only

No iOS support in MVP.

---

# Tech Stack

Frontend:

* Flutter

Native Android Layer:

* Kotlin

Communication:

* Flutter Method Channels

Android Services:

* Foreground Service (polls `UsageEvents` every 1s; watchdog-restarted via WorkManager)
* Overlay Service (`TYPE_APPLICATION_OVERLAY`)
* Usage Stats Service

Accessibility Service is intentionally not used — not required for time-based rules, and its use is a frequent Play Store review rejection trigger.

---

# User Flow

## First Launch

User opens application.

↓

Permission screen displayed.

↓

User grants all required permissions.

↓

Dashboard becomes available.

↓

Background monitoring starts.

---

## Instagram Session

User opens Instagram.

↓

Session timer starts.

↓

Application monitors usage duration.

↓

Rules are evaluated continuously.

↓

Cooldown may be triggered.

↓

Instagram becomes blocked.

↓

Cooldown timer starts.

↓

User waits until cooldown ends.

↓

Instagram becomes available again.

---

# Functional Requirements

## FR-001 Permission Setup

The application shall request all required permissions before monitoring begins.

Required permissions:

* Usage Access
* Display Over Other Apps
* Ignore Battery Optimization
* Notification Permission

The application shall redirect users to the corresponding Android settings screens.

---

## FR-002 Instagram Detection

The application shall detect when Instagram becomes the active foreground application by polling `UsageEvents.queryEvents()` every 1 second from the foreground service (not `queryUsageStats`, which is bucketed and unsuitable for near-real-time detection).

Instagram package:

com.instagram.android

Sessions under 15 seconds are ignored (grace period) to avoid false triggers from accidental taps or notification previews.

---

## FR-003 Session Tracking

The application shall:

* Start timing when Instagram becomes active.
* Stop timing when Instagram is closed or moved to the background.
* Store current session duration locally.

---

## FR-004 Cooldown Trigger (8-10 Minutes)

Condition:

* User spends between 8 and 10 minutes on Instagram.
* User exits Instagram.

Result:

* Cooldown = 20 minutes.
* Instagram becomes blocked.

---

## FR-005 Cooldown Trigger (10-20 Minutes)

Condition:

* User spends between 10 and 20 minutes on Instagram.
* User exits Instagram.

Result:

* Cooldown = 30 minutes.
* Instagram becomes blocked.

---

## FR-006 Hard Stop Rule

Condition:

* Session duration reaches 20 minutes.

Result:

* Instagram immediately blocked.
* Block screen displayed.
* Cooldown = 30 minutes.

No user action required.

---

## FR-007 Cooldown Enforcement

During cooldown:

* Instagram cannot be used.
* If user attempts to open Instagram, block screen must appear immediately.
* Cooldown countdown continues in background.

---

## FR-008 Cooldown Expiration

When cooldown reaches zero:

* Instagram access restored.
* User can start a new session.

Cooldown expiry shall be computed using `SystemClock.elapsedRealtime()`, not wall-clock time, so that changing the device date/time cannot bypass an active cooldown.

---

## FR-011 Permission Revocation Handling

If Usage Access or Overlay permission is revoked while the app is running, the app shall immediately return to the Permission Screen and treat Instagram as blocked (fail closed) until permissions are re-granted.

---

## FR-012 Service Resilience

The foreground service shall run with `START_STICKY`. A `WorkManager` periodic job (minimum ~15 min interval) shall act as a watchdog to restart the foreground service if it is killed by the OS or OEM background restrictions.

---

## FR-009 Dashboard

Dashboard shall display:

### Monitoring Status

Examples:

* Active
* Disabled

### Current Session Duration

Example:

12 Minutes

### Today's Usage

Example:

48 Minutes

### Cooldown Status

Examples:

* None
* Active

### Remaining Cooldown Time

Example:

17 Minutes

---

## FR-010 Block Screen

The application shall display a fullscreen block screen when Instagram is restricted.

Displayed information:

* Instagram Locked
* Session Limit Reached
* Usage Duration
* Cooldown Duration
* Remaining Time

The screen shall not provide:

* Skip button
* Unlock button
* Close button

---

# Non-Functional Requirements

## Performance

* App launch under 2 seconds.
* Monitoring must run continuously.
* Low battery impact.
* Minimal memory usage.

---

## Reliability

* Monitoring survives app backgrounding.
* Cooldown survives device lock/unlock.
* Cooldown survives device date/time changes (elapsedRealtime-based).
* Services restart when possible (WorkManager watchdog).

## Known Limitations (Accepted for MVP)

* Aggressive OEM battery managers (Samsung, Xiaomi, Oppo, etc.) may kill the background service beyond what stock Android battery optimization exemption prevents; requires manual OEM-specific whitelisting by the user.
* Uninstalling/reinstalling the app resets all state (no server-side persistence, per privacy requirements — no login/no cloud).

---

## Privacy

* No user account.
* No login.
* No cloud storage.
* No external server.
* No personal data collection.

---

# UI Requirements

Theme:

Background:
Black

Primary Color:
Red

Text:
White

Style:

* Minimal
* Functional
* Fast
* No animations
* No splash screen
* No onboarding flow

---

# Dashboard Screen Requirements

Components:

* App Title
* Monitoring Status Card
* Today's Usage Card
* Current Session Card
* Cooldown Card

Layout:

Single-page dashboard.

No tabs.

No navigation drawer.

No bottom navigation.

---

# Block Screen Requirements

Components:

* Lock Message
* Session Duration
* Cooldown Duration
* Countdown Timer

Layout:

Centered content.

Full screen overlay.

Black background.

Red accent elements.

---

# Data Storage

Local Storage Only

Store:

* Session Duration
* Today's Usage
* Cooldown Duration
* Cooldown Expiry Time

No database required.

No remote storage required.

---

# Out of Scope

The following are excluded from MVP:

* User Accounts
* Login
* Registration
* Cloud Sync
* Subscription Plans
* Payments
* Ads
* AI Features
* Analytics Dashboard
* Weekly Reports
* Multiple Social Apps
* YouTube Support
* Facebook Support
* Snapchat Support
* Reels Detection
* Animations
* Themes
* Social Features

---

# MVP Deliverables

1. Permission Setup Screen
2. Dashboard Screen
3. Block Screen
4. Instagram Session Monitoring
5. Cooldown Engine
6. Instagram Blocking Logic
7. Local Data Persistence
8. Background Monitoring Services

The MVP is considered complete when Instagram usage can be monitored, cooldowns can be enforced, and Instagram access can be blocked according to the defined rules.