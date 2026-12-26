package com.devpatel.feedlock.service

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.SystemClock
import android.provider.Settings
import androidx.core.app.NotificationCompat
import com.devpatel.feedlock.MainActivity
import com.devpatel.feedlock.channel.PermissionManager
import com.devpatel.feedlock.data.PrefsRepository
import com.devpatel.feedlock.data.SettingsRepository
import com.devpatel.feedlock.data.StatsLogic
import com.devpatel.feedlock.data.StatsRepository
import com.devpatel.feedlock.data.TodoRepository

/**
 * Foreground service: polls UsageEvents every 1s to detect Instagram
 * foreground/background transitions, tracks session duration, applies
 * cooldown rules on exit (FR-004/005) and hard-stop mid-session (FR-006).
 *
 * START_STICKY: OS attempts restart if killed. WatchdogWorker (Phase 3,
 * separate file) provides a second layer via periodic WorkManager job.
 */
class MonitorForegroundService : Service() {

    private lateinit var prefs: PrefsRepository
    private lateinit var usageStatsManager: UsageStatsManager

    private lateinit var workerThread: HandlerThread
    private lateinit var workerHandler: Handler

    private var lastEventQueryElapsed: Long = 0L
    private var lastEventQueryWallClock: Long = 0L
    private var isInstagramForeground: Boolean = false
    private var wasPermissionRevoked: Boolean = false
    private var hasSentTenMinNotification: Boolean = false
    private var lastMonitoredDayKey: String? = null
    private val pollRunnable = object : Runnable {
        override fun run() {
            tick()
            workerHandler.postDelayed(this, POLL_INTERVAL_MS)
        }
    }

    override fun onCreate() {
        super.onCreate()
        prefs = PrefsRepository(applicationContext)
        usageStatsManager =
            getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager

        workerThread = HandlerThread("FeedlockMonitorThread")
        workerThread.start()
        workerHandler = Handler(workerThread.looper)

        lastEventQueryWallClock = System.currentTimeMillis()
        lastEventQueryElapsed = SystemClock.elapsedRealtime()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startForeground(NOTIFICATION_ID, buildNotification())
        workerHandler.removeCallbacks(pollRunnable)
        workerHandler.post(pollRunnable)
        return START_STICKY
    }

    override fun onDestroy() {
        workerHandler.removeCallbacks(pollRunnable)
        workerThread.quitSafely()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    // ---------- Core tick ----------

    private fun tick() {
        // Fail-closed: if required permissions are gone, stop monitoring and
        // let MethodChannelHandler / Flutter side route the user back to
        // the permission screen. We do not attempt to guess Instagram state
        // without Usage Access.
        if (!PermissionManager.isGranted(applicationContext, PermissionManager.TYPE_USAGE_ACCESS) ||
            !PermissionManager.isGranted(applicationContext, PermissionManager.TYPE_OVERLAY)
        ) {
            handlePermissionRevoked()
            return
        }

        if (wasPermissionRevoked) {
            // Permissions were just restored — tear down the
            // permission-revoked overlay before resuming normal detection.
            wasPermissionRevoked = false
            stopOverlay()
        }

        val todayKey = StatsLogic.todayKey()
        if (todayKey != lastMonitoredDayKey) {
            try {
                StatsRepository(this).recordMonitored()
                lastMonitoredDayKey = todayKey
            } catch (_: Exception) {
            }
        }

        val instagramInForeground = isInstagramCurrentlyForeground()

        when {
            instagramInForeground && !isInstagramForeground -> onInstagramOpened()
            !instagramInForeground && isInstagramForeground -> onInstagramClosed()
            instagramInForeground && isInstagramForeground -> onInstagramOngoing()
        }
        if (!instagramInForeground) {
    val pausedAt = prefs.getSessionPausedAtElapsed()
    if (pausedAt != PrefsRepository.NO_SESSION &&
        SystemClock.elapsedRealtime() - pausedAt >= RESUME_WINDOW_MS
    ) {
        finalizeSession()
    }
}
        isInstagramForeground = instagramInForeground
    }

    // ---------- UsageEvents polling ----------

    private fun isInstagramCurrentlyForeground(): Boolean {
        val nowElapsed = SystemClock.elapsedRealtime()
        val nowWallClock = System.currentTimeMillis()

        val events: UsageEvents = usageStatsManager.queryEvents(
            lastEventQueryWallClock,
            nowWallClock
        )

        var latestForegroundPackage: String? = trackedForegroundPackage
        val event = UsageEvents.Event()

        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            when (event.eventType) {
                UsageEvents.Event.ACTIVITY_RESUMED, UsageEvents.Event.MOVE_TO_FOREGROUND -> {
                    latestForegroundPackage = event.packageName
                }
                UsageEvents.Event.ACTIVITY_PAUSED, UsageEvents.Event.MOVE_TO_BACKGROUND -> {
                    if (event.packageName == latestForegroundPackage) {
                        latestForegroundPackage = null
                    }
                }
            }
        }

        trackedForegroundPackage = latestForegroundPackage
        lastEventQueryWallClock = nowWallClock
        lastEventQueryElapsed = nowElapsed

        return latestForegroundPackage == INSTAGRAM_PACKAGE
    }

    private var trackedForegroundPackage: String? = null

    // ---------- Session lifecycle ----------

private fun onInstagramOpened() {
    val pausedAt = prefs.getSessionPausedAtElapsed()
    val nowElapsed = SystemClock.elapsedRealtime()

    val withinResumeWindow =
        pausedAt != PrefsRepository.NO_SESSION &&
        (nowElapsed - pausedAt) < RESUME_WINDOW_MS

    if (withinResumeWindow) {
        // Resume same session — keep original sessionStart, just clear pause.
        prefs.clearSessionPause()
    } else {
        // Fresh session (no prior pause, or resume window expired).
        prefs.clearSessionPause()
        prefs.setSessionStartElapsed(nowElapsed)
        hasSentTenMinNotification = false
    }

    if (prefs.isCooldownActive()) {
        launchOverlay()
    } else if (!withinResumeWindow) {
        try {
            if (SettingsRepository(this).isPauseEnabled() &&
                Settings.canDrawOverlays(this) &&
                TodoRepository(this).getPendingSorted().isNotEmpty()
            ) {
                PauseOverlayService.start(this)
            }
        } catch (_: Exception) {
        }
    }
}

    private fun onInstagramOngoing() {
        if (prefs.isCooldownActive()) {
            // Covers the case where cooldown started while Instagram was
            // already open (should not normally happen, but fail-safe).
            launchOverlay()
            return
        }

        val sessionStart = prefs.getSessionStartElapsed()
        if (sessionStart == PrefsRepository.NO_SESSION) return

        val sessionDurationMs = SystemClock.elapsedRealtime() - sessionStart
        if (sessionDurationMs >= TEN_MIN_MS && !hasSentTenMinNotification) {
        sendTenMinNotification()
        hasSentTenMinNotification = true
    }
        // FR-006: hard stop at 20 min, applies immediately, does not wait for exit.
        if (sessionDurationMs >= HARD_STOP_MS) {
            prefs.setLastSessionDurationMillis(sessionDurationMs)
            applyCooldown(HARD_STOP_COOLDOWN_MS)
            recordSessionUsage(sessionDurationMs)
            try {
                val stats = StatsRepository(this)
                stats.recordOpen()
                stats.recordSession(sessionDurationMs)
            } catch (_: Exception) {
            }
            prefs.clearSession()
            prefs.clearSessionPause()
            launchOverlay()
        }
    }

private fun onInstagramClosed() {
    stopOverlay()
    try {
        PauseOverlayService.stop(this)
    } catch (_: Exception) {
    }
    val sessionStart = prefs.getSessionStartElapsed()
    if (sessionStart == PrefsRepository.NO_SESSION) return

    // Don't finalize yet — mark paused. tick() will finalize this session
    // if Instagram doesn't reopen within RESUME_WINDOW_MS.
    prefs.setSessionPausedAtElapsed(SystemClock.elapsedRealtime())
}
    private fun finalizeSession() {
    val sessionStart = prefs.getSessionStartElapsed()
    prefs.clearSession()
    prefs.clearSessionPause()

    if (sessionStart == PrefsRepository.NO_SESSION) return

    val sessionDurationMs = SystemClock.elapsedRealtime() - sessionStart

    if (sessionDurationMs < GRACE_PERIOD_MS) return

    recordSessionUsage(sessionDurationMs)
    try {
        val stats = StatsRepository(this)
        stats.recordOpen()
        stats.recordSession(sessionDurationMs)
    } catch (_: Exception) {
    }

    when {
        sessionDurationMs >= EIGHT_MIN_MS && sessionDurationMs < TEN_MIN_MS -> {
            prefs.setLastSessionDurationMillis(sessionDurationMs)
            applyCooldown(SHORT_COOLDOWN_MS)
        }
        sessionDurationMs >= TEN_MIN_MS && sessionDurationMs < HARD_STOP_MS -> {
            prefs.setLastSessionDurationMillis(sessionDurationMs)
            applyCooldown(LONG_COOLDOWN_MS)
        }
        else -> {
            // Under 8 minutes: no cooldown.
        }
    }
}
    private fun recordSessionUsage(durationMs: Long) {
        prefs.addTodayUsageMillis(durationMs)
    }

    private fun applyCooldown(durationMs: Long) {
        val endElapsed = SystemClock.elapsedRealtime() + durationMs
        prefs.setCooldown(endElapsed, durationMs)
    }

    private fun launchOverlay() {
        try {
            PauseOverlayService.stop(this)
        } catch (_: Exception) {
        }
        val overlayIntent = Intent(this, OverlayService::class.java)
        startService(overlayIntent)
    }
    
    private fun stopOverlay() {                                    // ADD THIS
        stopService(Intent(this, OverlayService::class.java))       // ADD THIS
    }      
        private fun handlePermissionRevoked() {
        // Fail closed: we've lost the ability to detect Instagram's
        // foreground state (that's the permission that just got revoked),
        // so isInstagramForeground can no longer be trusted. Show the
        // overlay unconditionally, tagged as permission-revoked so
        // OverlayService knows not to run a cooldown countdown.
        val overlayIntent = Intent(this, OverlayService::class.java).apply {
            putExtra(OverlayService.EXTRA_REASON, OverlayService.REASON_PERMISSION_REVOKED)
        }
        startService(overlayIntent)
        wasPermissionRevoked = true
    }

    // ---------- Notification ----------

    private fun buildNotification(): android.app.Notification {
        val channelId = ensureNotificationChannel()

        val openAppIntent = Intent(this, MainActivity::class.java)
        val contentPendingIntent = android.app.PendingIntent.getActivity(
            this,
            0,
            openAppIntent,
            android.app.PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, channelId)
            .setContentTitle("Feedlock is active")
            .setContentText("Monitoring Instagram usage")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setOngoing(true)
            .setContentIntent(contentPendingIntent)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
    }
    private fun sendTenMinNotification() {
    val channelId = ensureNotificationChannel()
    val notification = NotificationCompat.Builder(this, channelId)
        .setContentTitle("Feedlock")
        .setContentText("You've spent 10 minutes on Instagram")
        .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
        .setPriority(NotificationCompat.PRIORITY_DEFAULT)
        .setAutoCancel(true)
        .build()

    val manager = getSystemService(NotificationManager::class.java)
    manager.notify(TEN_MIN_NOTIFICATION_ID, notification)
}
    private fun ensureNotificationChannel(): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)
            val channel = NotificationChannel(
                NOTIFICATION_CHANNEL_ID,
                "Feedlock Monitoring",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Persistent notification while Feedlock monitors Instagram usage"
                setShowBadge(false)
            }
            manager.createNotificationChannel(channel)
        }
        return NOTIFICATION_CHANNEL_ID
    }

    companion object {
        private const val INSTAGRAM_PACKAGE = "com.instagram.android"

        private const val POLL_INTERVAL_MS = 1000L
        private const val GRACE_PERIOD_MS = 15_000L
        private const val RESUME_WINDOW_MS = 90_000L

        private const val EIGHT_MIN_MS = 8 * 60 * 1000L
        private const val TEN_MIN_MS = 10 * 60 * 1000L
        private const val HARD_STOP_MS = 20 * 60 * 1000L

        private const val SHORT_COOLDOWN_MS = 20 * 60 * 1000L
        private const val LONG_COOLDOWN_MS = 30 * 60 * 1000L
        private const val HARD_STOP_COOLDOWN_MS = 30 * 60 * 1000L

        private const val NOTIFICATION_ID = 1001
        private const val NOTIFICATION_CHANNEL_ID = "feedlock_monitoring"
        private const val TEN_MIN_NOTIFICATION_ID = 1002
    }
}