package com.devpatel.feedlock.service

import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.text.TextUtils
import android.view.Gravity
import android.view.KeyEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import com.devpatel.feedlock.data.Todo
import com.devpatel.feedlock.data.TodoRepository
import com.devpatel.feedlock.reminder.TodoScheduler

/**
 * Draws a brief, dismissible pause prompt over Instagram on a fresh open
 * when at least one pending Focus Task exists. Separate from [OverlayService]
 * so the enforcement block overlay remains isolated.
 */
class PauseOverlayService : Service() {

    private var windowManager: WindowManager? = null
    private var overlayView: View? = null

    private val handler = Handler(Looper.getMainLooper())
    private var unlockElapsed: Long = 0L

    private lateinit var promptView: LinearLayout
    private lateinit var taskView: LinearLayout
    private lateinit var continueButton: TextView

    private val countdownRunnable = object : Runnable {
        override fun run() {
            updateContinueButtonState()
            if (SystemClock.elapsedRealtime() < unlockElapsed) {
                handler.postDelayed(this, COUNTDOWN_TICK_MS)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (overlayView != null) {
            return START_NOT_STICKY
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(this)) {
            stopSelf()
            return START_NOT_STICKY
        }

        val topTask = TodoRepository(applicationContext).getPendingSorted().firstOrNull()
        if (topTask == null) {
            stopSelf()
            return START_NOT_STICKY
        }

        unlockElapsed = SystemClock.elapsedRealtime() + WAIT_DURATION_MS
        showOverlay(topTask)
        updateContinueButtonState()
        handler.postDelayed(countdownRunnable, COUNTDOWN_TICK_MS)

        return START_NOT_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacks(countdownRunnable)
        removeOverlay()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun showOverlay(task: Todo) {
        val view = buildOverlayView(task)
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
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.OPAQUE
        )
        params.gravity = Gravity.CENTER

        windowManager?.addView(view, params)
    }

    private fun removeOverlay() {
        val view = overlayView ?: return
        try {
            windowManager?.removeView(view)
        } catch (_: IllegalArgumentException) {
            // View already detached.
        }
        overlayView = null
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    private fun buildOverlayView(task: Todo): View {
        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.parseColor(COLOR_BACKGROUND))
            isFocusableInTouchMode = true
            isFocusable = true
            setOnKeyListener { _, keyCode, event ->
                if (keyCode != KeyEvent.KEYCODE_BACK) {
                    return@setOnKeyListener false
                }
                if (SystemClock.elapsedRealtime() < unlockElapsed) {
                    // Consume Back only while the 10-second wait is active.
                    true
                } else {
                    if (event.action == KeyEvent.ACTION_UP) {
                        stopSelf()
                    }
                    true
                }
            }
        }

        promptView = buildPromptView(task)
        taskView = buildTaskView(task)
        taskView.visibility = View.GONE

        root.addView(promptView)
        root.addView(taskView)
        return root
    }

    private fun buildPromptView(task: Todo): LinearLayout {
        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                gravity = Gravity.CENTER
            }
            setPadding(dp(24), dp(24), dp(24), dp(24))
        }

        val header = TextView(this).apply {
            text = "Take a moment"
            setTextColor(Color.parseColor(COLOR_TEXT_SECONDARY))
            textSize = 13f
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(12))
        }

        val taskCard = buildTaskTitleCard(task.title)

        val doTaskButton = createButton(
            label = "Do this task",
            fillColor = COLOR_TEXT_PRIMARY,
            borderColor = null,
            textColor = COLOR_TEXT_ON_LIGHT
        ).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(24)
            }
            setOnClickListener {
                promptView.visibility = View.GONE
                taskView.visibility = View.VISIBLE
            }
        }

        continueButton = createButton(
            label = "Continue (10s)",
            fillColor = null,
            borderColor = COLOR_BORDER,
            textColor = COLOR_TEXT_SECONDARY
        ).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(12)
            }
            isEnabled = false
            setOnClickListener {
                if (SystemClock.elapsedRealtime() >= unlockElapsed) {
                    stopSelf()
                }
            }
        }

        container.addView(header)
        container.addView(taskCard)
        container.addView(doTaskButton)
        container.addView(continueButton)
        return container
    }

    private fun buildTaskView(task: Todo): LinearLayout {
        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                gravity = Gravity.CENTER
            }
            setPadding(dp(24), dp(24), dp(24), dp(24))
        }

        val header = TextView(this).apply {
            text = "Focus Task"
            setTextColor(Color.parseColor(COLOR_TEXT_SECONDARY))
            textSize = 13f
            gravity = Gravity.CENTER
            setPadding(0, 0, 0, dp(12))
        }

        val taskCard = buildTaskTitleCard(task.title)

        val doneButton = createButton(
            label = "Done",
            fillColor = COLOR_TEXT_PRIMARY,
            borderColor = null,
            textColor = COLOR_TEXT_ON_LIGHT
        ).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(24)
            }
            setOnClickListener {
                completeTaskAndDismiss(task.id)
            }
        }

        val backButton = createButton(
            label = "Back",
            fillColor = null,
            borderColor = COLOR_BORDER,
            textColor = COLOR_TEXT_PRIMARY
        ).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(12)
            }
            setOnClickListener {
                taskView.visibility = View.GONE
                promptView.visibility = View.VISIBLE
            }
        }

        container.addView(header)
        container.addView(taskCard)
        container.addView(doneButton)
        container.addView(backButton)
        return container
    }

    private fun buildTaskTitleCard(title: String): LinearLayout {
        val card = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            minimumHeight = dp(56)
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
        }

        val topDivider = View(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(1)
            )
            setBackgroundColor(Color.parseColor(COLOR_DIVIDER))
        }

        val titleView = TextView(this).apply {
            text = title
            setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
            textSize = 20f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            maxLines = 2
            ellipsize = TextUtils.TruncateAt.END
            setPadding(dp(12), dp(18), dp(12), dp(18))
        }

        val bottomDivider = View(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(1)
            )
            setBackgroundColor(Color.parseColor(COLOR_DIVIDER))
        }

        card.addView(topDivider)
        card.addView(titleView)
        card.addView(bottomDivider)
        return card
    }

    private fun createButton(
        label: String,
        fillColor: String?,
        borderColor: String?,
        textColor: String
    ): TextView {
        return TextView(this).apply {
            text = label
            setTextColor(Color.parseColor(textColor))
            textSize = 16f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            minHeight = dp(52)
            background = GradientDrawable().apply {
                setColor(if (fillColor != null) Color.parseColor(fillColor) else Color.TRANSPARENT)
                if (borderColor != null) {
                    setStroke(dp(1), Color.parseColor(borderColor))
                }
                cornerRadius = dp(14).toFloat()
            }
            setPadding(dp(24), dp(14), dp(24), dp(14))
        }
    }

    private fun updateContinueButtonState() {
        val remainingMs = unlockElapsed - SystemClock.elapsedRealtime()
        if (remainingMs <= 0L) {
            continueButton.isEnabled = true
            continueButton.text = "Continue"
            continueButton.setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
            continueButton.alpha = 1.0f
        } else {
            val remainingSeconds = (remainingMs + 999L) / 1000L
            continueButton.isEnabled = false
            continueButton.text = "Continue (${remainingSeconds}s)"
            continueButton.setTextColor(Color.parseColor(COLOR_TEXT_SECONDARY))
            continueButton.alpha = 0.6f
        }
    }

    private fun completeTaskAndDismiss(taskId: String) {
        try {
            TodoRepository(applicationContext).setDone(taskId, true)
            TodoScheduler.cancel(applicationContext, taskId)
            TodoScheduler.cancelNotification(applicationContext, taskId)
        } catch (_: Exception) {
            // Do not trap the user on the pause overlay if persistence fails.
        }
        stopSelf()
    }

    companion object {
        private const val WAIT_DURATION_MS = 10_000L
        private const val COUNTDOWN_TICK_MS = 250L

        private const val COLOR_BACKGROUND = "#0D0D0F"
        private const val COLOR_DIVIDER = "#26262B"
        private const val COLOR_BORDER = "#34343A"
        private const val COLOR_TEXT_PRIMARY = "#F4F4F5"
        private const val COLOR_TEXT_SECONDARY = "#A1A1A6"
        private const val COLOR_TEXT_ON_LIGHT = "#0D0D0F"

        fun start(context: Context) {
            context.startService(Intent(context, PauseOverlayService::class.java))
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, PauseOverlayService::class.java))
        }
    }
}
