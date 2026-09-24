package com.devpatel.feedlock.service

import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.os.Build
import android.os.CountDownTimer
import android.os.IBinder
import android.os.SystemClock
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import com.devpatel.feedlock.channel.PermissionManager
import com.devpatel.feedlock.data.PrefsRepository

/**
 * Draws the fullscreen, non-dismissible block screen over Instagram via
 * TYPE_APPLICATION_OVERLAY. Native View, not Flutter — must be bulletproof,
 * zero animation, and work even if Flutter engine state is unhealthy.
 *
 * No close/skip/unlock button per FR-010. Back button is intercepted and
 * consumed (does nothing).
 */
class OverlayService : Service() {

    private var windowManager: WindowManager? = null
    private var overlayView: View? = null
    private var countdownTimer: CountDownTimer? = null
    private lateinit var prefs: PrefsRepository

    private lateinit var usedLabel: TextView
    private lateinit var cooldownLabel: TextView
    private lateinit var remainingLabel: TextView

    override fun onCreate() {
        super.onCreate()
        prefs = PrefsRepository(applicationContext)
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
    }

    private var blockReason: String? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        blockReason = intent?.getStringExtra(EXTRA_REASON)

        // Fail-closed: never show the overlay without confirming permission
        // is actually granted (permission could be revoked between the
        // monitor service's check and this service starting).
        if (!PermissionManager.isGranted(applicationContext, PermissionManager.TYPE_OVERLAY)) {
            stopSelf()
            return START_NOT_STICKY
        }

        if (overlayView == null) {
            showOverlay()
        }
        startCountdown()
        return START_STICKY
    }

    override fun onDestroy() {
        countdownTimer?.cancel()
        removeOverlay()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    // ---------- View construction ----------

    private fun showOverlay() {
        val view = buildOverlayView()
        overlayView = view

        val overlayType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_SYSTEM_ALERT
        }

        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            overlayType,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE.inv().let {
                // We WANT focus so the back button can be intercepted and
                // consumed (FR-010: no way to dismiss). Do not set
                // FLAG_NOT_FOCUSABLE.
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
            },
            android.graphics.PixelFormat.OPAQUE
        )
        params.gravity = Gravity.CENTER

        windowManager?.addView(view, params)
    }

    private fun removeOverlay() {
        val view = overlayView ?: return
        try {
            windowManager?.removeView(view)
        } catch (e: IllegalArgumentException) {
            // View already detached (e.g. window manager gone) — safe to ignore.
        }
        overlayView = null
    }

    private fun buildOverlayView(): View {
        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.parseColor(COLOR_BACKGROUND))
            isFocusableInTouchMode = true
            isFocusable = true
            setOnKeyListener { _, keyCode, event ->
                // Consume back button entirely — no dismissal path (FR-010).
                keyCode == KeyEvent.KEYCODE_BACK && event.action == KeyEvent.ACTION_UP
            }
        }

        val content = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            val params = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT
            )
            params.gravity = Gravity.CENTER
            layoutParams = params
            setPadding(64, 64, 64, 64)
        }

        val lockTitle = TextView(this).apply {
            text = "Instagram Locked"
            setTextColor(Color.parseColor(COLOR_ACCENT))
            textSize = 26f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }

        val sessionLimitLabel = TextView(this).apply {
            text = "Session Limit Reached"
            setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
            textSize = 16f
            gravity = Gravity.CENTER
            setPadding(0, 24, 0, 48)
        }

        usedLabel = TextView(this).apply {
            setTextColor(Color.parseColor(COLOR_TEXT_SECONDARY))
            textSize = 16f
            gravity = Gravity.CENTER
        }

        cooldownLabel = TextView(this).apply {
            setTextColor(Color.parseColor(COLOR_TEXT_SECONDARY))
            textSize = 16f
            gravity = Gravity.CENTER
            setPadding(0, 8, 0, 32)
        }

        remainingLabel = TextView(this).apply {
            setTextColor(Color.parseColor(COLOR_ACCENT))
            textSize = 32f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }

        content.addView(lockTitle)
        content.addView(sessionLimitLabel)
        content.addView(usedLabel)
        content.addView(cooldownLabel)
        content.addView(remainingLabel)
        root.addView(content)

        return root
    }

    // ---------- Countdown ----------

    private fun startCountdown() {
        countdownTimer?.cancel()

        if (blockReason == REASON_PERMISSION_REVOKED) {
            // No cooldown countdown applies — permission absence is what's
            // blocking. Stays up until MonitorForegroundService calls
            // stopOverlay() once permissions are re-granted.
            updatePermissionRevokedLabels()
            return
        }

        if (!prefs.isCooldownActive()) {
            // Cooldown already expired (or was never active) by the time we
            // got here — nothing to block, tear down immediately.
            stopSelf()
            return
        }

        val remainingMs = prefs.getCooldownEndElapsed() - SystemClock.elapsedRealtime()
        updateStaticLabels()

        countdownTimer = object : CountDownTimer(remainingMs, 1000L) {
            override fun onTick(millisUntilFinished: Long) {
                remainingLabel.text = formatCountdown(millisUntilFinished)
            }

            override fun onFinish() {
                // Re-verify against PrefsRepository (authoritative, self-heals
                // across reboot) rather than trusting this timer alone.
                if (prefs.isCooldownActive()) {
                    // Rare: clock drift meant we finished early; recheck shortly.
                    startCountdown()
                } else {
                    stopSelf()
                }
            }
        }.start()
    }

    private fun updateStaticLabels() {
        val cooldownTotalMs = prefs.getCooldownRemainingSnapshot()
        val usedMs = prefs.getLastSessionDurationMillis()
        usedLabel.text = "Used: ${formatMinutes(usedMs)}"
        cooldownLabel.text = "Cooldown: ${formatMinutes(cooldownTotalMs)}"
    }
    private fun updatePermissionRevokedLabels() {
        usedLabel.text = ""
        cooldownLabel.text = "Permission required"
        remainingLabel.text = "Reopen app to continue"
    }
    private fun formatMinutes(ms: Long): String {
        val totalMinutes = (ms / 60000L).toInt()
        return "$totalMinutes Minutes"
    }

    private fun formatCountdown(ms: Long): String {
        val totalSeconds = (ms / 1000L).coerceAtLeast(0L)
        val minutes = totalSeconds / 60
        val seconds = totalSeconds % 60
        return String.format("%02d:%02d", minutes, seconds)
    }

    companion object {
        const val EXTRA_REASON = "reason"
        const val REASON_PERMISSION_REVOKED = "permission_revoked"

        private const val COLOR_BACKGROUND = "#0D0D0F"
        private const val COLOR_ACCENT = "#E5484D"
        private const val COLOR_TEXT_PRIMARY = "#F4F4F5"
        private const val COLOR_TEXT_SECONDARY = "#8A8A8E"

        fun start(context: Context) {
            context.startService(Intent(context, OverlayService::class.java))
        }
    }
}