package com.devpatel.feedlock.service

import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.CountDownTimer
import android.os.IBinder
import android.os.SystemClock
import android.text.TextUtils
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import com.devpatel.feedlock.channel.PermissionManager
import com.devpatel.feedlock.data.PrefsRepository
import com.devpatel.feedlock.data.Todo
import com.devpatel.feedlock.data.TodoRepository
import com.devpatel.feedlock.reminder.TodoScheduler
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Draws the fullscreen, non-dismissible block screen over Instagram via
 * TYPE_APPLICATION_OVERLAY. Native View, not Flutter — must be bulletproof,
 * zero animation, and work even if Flutter engine state is unhealthy.
 *
 * No close/skip/unlock button per FR-010. Back button is intercepted and
 * consumed (does nothing). Provides a "Work" button to view and complete
 * pending Focus Tasks during cooldown.
 */
class OverlayService : Service() {

    private var windowManager: WindowManager? = null
    private var overlayView: View? = null
    private var countdownTimer: CountDownTimer? = null
    private lateinit var prefs: PrefsRepository

    private lateinit var countdownView: LinearLayout
    private lateinit var workView: LinearLayout
    private lateinit var tasksContainer: LinearLayout
    private lateinit var workButton: TextView
    private var showAllTasks = false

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

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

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

        // 1. Countdown view
        countdownView = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            val params = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT
            )
            params.gravity = Gravity.CENTER
            layoutParams = params
            setPadding(dp(24), dp(24), dp(24), dp(24))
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
            setPadding(0, dp(12), 0, dp(24))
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
            setPadding(0, dp(4), 0, dp(16))
        }

        remainingLabel = TextView(this).apply {
            setTextColor(Color.parseColor(COLOR_ACCENT))
            textSize = 32f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }

        workButton = TextView(this).apply {
            text = "Work"
            setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
            textSize = 16f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                setColor(Color.parseColor(COLOR_ACCENT))
                cornerRadius = dp(8).toFloat()
            }
            setPadding(dp(36), dp(12), dp(36), dp(12))
            val btnParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(28)
                gravity = Gravity.CENTER_HORIZONTAL
            }
            layoutParams = btnParams
            setOnClickListener {
                showAllTasks = false
                renderTasks()
                countdownView.visibility = View.GONE
                workView.visibility = View.VISIBLE
            }
        }

        countdownView.addView(lockTitle)
        countdownView.addView(sessionLimitLabel)
        countdownView.addView(usedLabel)
        countdownView.addView(cooldownLabel)
        countdownView.addView(remainingLabel)
        countdownView.addView(workButton)

        // 2. Work view
        workView = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
            setPadding(dp(16), dp(28), dp(16), dp(16))
            visibility = View.GONE
        }

        val workHeader = TextView(this).apply {
            text = "Focus Tasks"
            setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
            textSize = 22f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(0, dp(8), 0, dp(16))
        }

        tasksContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
        }

        val scrollView = ScrollView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                0,
                1.0f
            )
            isVerticalScrollBarEnabled = true
            addView(tasksContainer)
        }

        val backButton = TextView(this).apply {
            text = "Back"
            setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
            textSize = 16f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                setColor(Color.parseColor(COLOR_SURFACE))
                setStroke(dp(1), Color.parseColor(COLOR_BORDER))
                cornerRadius = dp(8).toFloat()
            }
            setPadding(dp(24), dp(14), dp(24), dp(14))
            val backParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(12)
            }
            layoutParams = backParams
            setOnClickListener {
                workView.visibility = View.GONE
                countdownView.visibility = View.VISIBLE
            }
        }

        workView.addView(workHeader)
        workView.addView(scrollView)
        workView.addView(backButton)

        root.addView(countdownView)
        root.addView(workView)

        return root
    }

    private fun renderTasks() {
        tasksContainer.removeAllViews()
        val repo = TodoRepository(applicationContext)
        val pendingTasks = repo.getPendingSorted()

        if (pendingTasks.isEmpty()) {
            val emptyLabel = TextView(this).apply {
                text = "No pending tasks"
                setTextColor(Color.parseColor(COLOR_TEXT_SECONDARY))
                textSize = 16f
                gravity = Gravity.CENTER
                setPadding(0, dp(64), 0, 0)
            }
            tasksContainer.addView(emptyLabel)
            return
        }

        val visibleTasks = if (showAllTasks) pendingTasks else pendingTasks.take(COLLAPSED_TASK_COUNT)
        for (task in visibleTasks) {
            tasksContainer.addView(buildTaskRow(task))
        }
        
        val hiddenCount = pendingTasks.size - visibleTasks.size
        if (hiddenCount > 0) {
            val showMore = TextView(this).apply {
                text = "Show more ($hiddenCount)"
                setTextColor(Color.parseColor(COLOR_ACCENT))
                textSize = 14f
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                setPadding(0, dp(12), 0, dp(12))
                setOnClickListener {
                    showAllTasks = true
                    renderTasks()
                }
            }
            tasksContainer.addView(showMore)
        }
    }

    private fun buildTaskRow(task: Todo): View {
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            val params = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                setMargins(0, 0, 0, dp(8))
            }
            layoutParams = params
            background = GradientDrawable().apply {
                setColor(Color.parseColor(COLOR_SURFACE))
                setStroke(dp(1), Color.parseColor(COLOR_BORDER))
                cornerRadius = dp(8).toFloat()
            }
            setPadding(dp(12), dp(12), dp(12), dp(12))
        }

        // Priority badge
        val (priorityText, priorityColor) = when (task.priority) {
            0 -> "HIGH" to Color.parseColor(COLOR_ACCENT)
            1 -> "MED" to Color.parseColor(COLOR_ACCENT)
            else -> "LOW" to Color.parseColor(COLOR_TEXT_SECONDARY)
        }

        val priorityLabel = TextView(this).apply {
            text = priorityText
            setTextColor(priorityColor)
            textSize = 11f
            typeface = Typeface.DEFAULT_BOLD
            setPadding(0, 0, dp(10), 0)
        }

        // Text container (title + due)
        val textContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            val params = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1.0f)
            layoutParams = params
        }

        val titleView = TextView(this).apply {
            text = task.title
            setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
            textSize = 15f
            maxLines = 2
            ellipsize = TextUtils.TruncateAt.END
        }
        textContainer.addView(titleView)

        if (task.description.isNotBlank()) {
            val descView = TextView(this).apply {
                text = task.description
                setTextColor(Color.parseColor(COLOR_TEXT_SECONDARY))
                textSize = 12f
                maxLines = 1
                ellipsize = TextUtils.TruncateAt.END
                setPadding(0, dp(2), 0, 0)
            }
            textContainer.addView(descView)
        }

        if (task.dueAtMillis != null) {
            val isOverdue = task.dueAtMillis < System.currentTimeMillis()
            val dueColor = if (isOverdue) Color.parseColor(COLOR_ACCENT) else Color.parseColor(COLOR_TEXT_SECONDARY)
            val formattedDue = SimpleDateFormat("d MMM, h:mm a", Locale.US).format(Date(task.dueAtMillis))

            val dueView = TextView(this).apply {
                text = formattedDue
                setTextColor(dueColor)
                textSize = 12f
                setPadding(0, dp(3), 0, 0)
            }
            textContainer.addView(dueView)
        }

        // Done button
        val doneBtn = TextView(this).apply {
            text = "Done"
            setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
            textSize = 13f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            background = GradientDrawable().apply {
                setColor(Color.parseColor(COLOR_ACCENT))
                cornerRadius = dp(6).toFloat()
            }
            setPadding(dp(14), dp(8), dp(14), dp(8))
            val btnParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                marginStart = dp(8)
            }
            layoutParams = btnParams
            setOnClickListener {
                val repo = TodoRepository(applicationContext)
                repo.setDone(task.id, true)
                TodoScheduler.cancel(applicationContext, task.id)
                TodoScheduler.cancelNotification(applicationContext, task.id)
                renderTasks()
            }
        }

        row.addView(priorityLabel)
        row.addView(textContainer)
        row.addView(doneBtn)

        return row
    }

    // ---------- Countdown ----------

    private fun startCountdown() {
        countdownTimer?.cancel()

        if (blockReason == REASON_PERMISSION_REVOKED) {
            // No cooldown countdown applies — permission absence is what's
            // blocking. Stays up until MonitorForegroundService calls
            // stopOverlay() once permissions are re-granted.
            updatePermissionRevokedLabels()
            workButton.visibility = View.GONE
            return
        }

        workButton.visibility = View.VISIBLE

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
        private const val COLOR_SURFACE = "#18181B"
        private const val COLOR_BORDER = "#27272A"
        private const val COLOR_ACCENT = "#E5484D"
        private const val COLOR_TEXT_PRIMARY = "#F4F4F5"
        private const val COLOR_TEXT_SECONDARY = "#8A8A8E"
        private const val COLLAPSED_TASK_COUNT = 3

        fun start(context: Context) {
            context.startService(Intent(context, OverlayService::class.java))
        }
    }
}
