package com.devpatel.feedlock.service

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.text.TextUtils
import android.view.Gravity
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import com.devpatel.feedlock.data.LimitsLogic
import com.devpatel.feedlock.data.LimitsRepository
import com.devpatel.feedlock.data.StatsLogic
import com.devpatel.feedlock.data.StatsRepository
import com.devpatel.feedlock.data.SurfaceLedger
import com.devpatel.feedlock.data.SurfaceType
import com.devpatel.feedlock.data.Todo
import com.devpatel.feedlock.data.TodoRepository
import com.devpatel.feedlock.reminder.TodoScheduler

/**
 * Renders staged scroll-limit overlays (Nudge, Soft, Hard) using
 * TYPE_ACCESSIBILITY_OVERLAY windows owned by [InstagramAccessibilityService].
 *
 * Covers only the scroll container bounds (leaving top bar and bottom tabs
 * uncovered) and fails open if valid bounds cannot be determined.
 */
class LimitOverlayController(
    private val service: AccessibilityService,
    private val onStateChanged: () -> Unit = {}
) {

    private val windowManager: WindowManager? =
        service.getSystemService(Context.WINDOW_SERVICE) as? WindowManager

    private val activeViews = mutableListOf<View>()

    private var lastStage: OverlayStage? = null
    private var lastSurface: SurfaceType? = null
    private var lastUsed: Int = -1
    private var lastLimit: Int = -1
    private var lastBounds: Rect? = null

    fun render(output: EnforcerOutput, containerBounds: Rect?) {
        if (output.stage == OverlayStage.NONE || output.surface == SurfaceType.UNKNOWN) {
            dismiss()
            return
        }

        val bounds = resolveBounds(containerBounds)
        if (bounds == null) {
            dismiss()
            return
        }

        if (activeViews.isNotEmpty() &&
            lastStage == output.stage &&
            lastSurface == output.surface &&
            lastUsed == output.usedItems &&
            lastLimit == output.effectiveLimit &&
            lastBounds == bounds
        ) {
            return
        }

        dismiss()

        lastStage = output.stage
        lastSurface = output.surface
        lastUsed = output.usedItems
        lastLimit = output.effectiveLimit
        lastBounds = Rect(bounds)

        when (output.stage) {
            OverlayStage.NUDGE -> showNudge(output, bounds)
            OverlayStage.SOFT -> showSoft(output, bounds)
            OverlayStage.HARD -> showHard(output, bounds)
            OverlayStage.NONE -> Unit
        }
    }

    fun dismiss() {
        val wm = windowManager
        for (view in activeViews) {
            try {
                wm?.removeView(view)
            } catch (_: IllegalArgumentException) {
                // View already detached.
            }
        }
        activeViews.clear()
        lastStage = null
        lastSurface = null
        lastUsed = -1
        lastLimit = -1
        lastBounds = null
    }

    // ---------- Nudge ----------

    private fun showNudge(output: EnforcerOutput, bounds: Rect) {
        val wm = windowManager ?: return

        val progressBar = createProgressBar(output.usedItems, output.effectiveLimit)
        val barParams = createOverlayParams(
            x = bounds.left,
            y = bounds.top,
            width = bounds.width(),
            height = dp(3),
            touchable = false
        )
        addOverlayView(wm, progressBar, barParams)

        val banner = buildNudgeBanner(output)
        banner.measure(
            View.MeasureSpec.makeMeasureSpec(bounds.width() - dp(24), View.MeasureSpec.AT_MOST),
            View.MeasureSpec.makeMeasureSpec(bounds.height(), View.MeasureSpec.AT_MOST)
        )
        val bannerWidth = (bounds.width() - dp(24)).coerceAtLeast(dp(160))
        val bannerHeight = banner.measuredHeight.coerceAtLeast(dp(48))
        val bannerX = bounds.left + ((bounds.width() - bannerWidth) / 2)
        val bannerY = (bounds.bottom - bannerHeight - dp(12)).coerceAtLeast(bounds.top + dp(8))

        val bannerParams = createOverlayParams(
            x = bannerX,
            y = bannerY,
            width = bannerWidth,
            height = bannerHeight,
            touchable = true
        )
        addOverlayView(wm, banner, bannerParams)
    }

    private fun buildNudgeBanner(output: EnforcerOutput): LinearLayout {
        val label = surfaceWord(output.surface, output.remainingItems)
        return LinearLayout(service).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            background = GradientDrawable().apply {
                setColor(Color.parseColor(COLOR_SURFACE_ALPHA))
                setStroke(dp(1), Color.parseColor(COLOR_BORDER))
                cornerRadius = dp(12).toFloat()
            }
            setPadding(dp(14), dp(10), dp(10), dp(10))

            val message = TextView(service).apply {
                text = "${output.remainingItems} $label left today"
                setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
                textSize = 13f
                typeface = Typeface.DEFAULT_BOLD
                layoutParams = LinearLayout.LayoutParams(
                    0,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                    1f
                )
            }

            val taskButton = TextView(service).apply {
                text = "Task"
                setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
                textSize = 12f
                typeface = Typeface.DEFAULT_BOLD
                background = GradientDrawable().apply {
                    setColor(Color.parseColor(COLOR_ACCENT))
                    cornerRadius = dp(8).toFloat()
                }
                setPadding(dp(12), dp(6), dp(12), dp(6))
                setOnClickListener {
                    lastBounds?.let { bounds ->
                        dismiss()
                        showNudgeTaskCard(output, bounds)
                    }
                }
            }

            addView(message)
            addView(taskButton)
        }
    }

    private fun showNudgeTaskCard(output: EnforcerOutput, bounds: Rect) {
        val wm = windowManager ?: return
        val root = createCardBackdrop()
        val card = createCardContainer()
        val topTask = TodoRepository(service).getPendingSorted().firstOrNull()
        val statusText = createStatusTextView()

        val title = TextView(service).apply {
            text = "Focus task"
            setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
            textSize = 18f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        }
        card.addView(title)

        if (topTask != null) {
            card.addView(buildTaskBox(topTask).apply {
                (layoutParams as LinearLayout.LayoutParams).topMargin = dp(16)
            })
            card.addView(statusText)
            card.addView(createButton("Done", COLOR_ACCENT, null, COLOR_TEXT_PRIMARY).apply {
                (layoutParams as LinearLayout.LayoutParams).topMargin = dp(16)
                setOnClickListener {
                    handleTaskDone(output.surface, topTask, statusText)
                }
            })
        } else {
            card.addView(createSubtitle("No tasks yet. Add one in Feedlock.").apply {
                (layoutParams as LinearLayout.LayoutParams).topMargin = dp(12)
            })
        }

        card.addView(createButton("Back", COLOR_SURFACE, COLOR_BORDER, COLOR_TEXT_PRIMARY).apply {
            (layoutParams as LinearLayout.LayoutParams).topMargin = dp(10)
            setOnClickListener {
                dismiss()
                render(output, bounds)
            }
        })

        root.addView(card)
        addOverlayView(
            wm,
            root,
            createOverlayParams(bounds.left, bounds.top, bounds.width(), bounds.height(), touchable = true)
        )
    }

    // ---------- Soft ----------

    private fun showSoft(output: EnforcerOutput, bounds: Rect) {
        val wm = windowManager ?: return
        val limitsRepo = LimitsRepository(service)
        val settings = limitsRepo.getSettings()
        val surfaceConfig = settings.configFor(output.surface)
        val surfaceLedger = limitsRepo.getTodayLedger().forSurface(output.surface) ?: SurfaceLedger()
        val canGrace = surfaceConfig != null && LimitsLogic.canUseGrace(surfaceConfig, surfaceLedger)

        val root = createCardBackdrop()
        val mainCard = createCardContainer()
        val taskCard = createCardContainer().apply { visibility = View.GONE }

        val minutes = todayScrollMinutes()
        val minuteWord = if (minutes == 1L) "minute" else "minutes"
        val surfacePlural = surfaceWord(output.surface, 2)

        mainCard.addView(createProgressBar(output.usedItems, output.effectiveLimit).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dp(6)
            )
        })

        mainCard.addView(TextView(service).apply {
            text = "${output.usedItems} / ${output.effectiveLimit} $surfacePlural today"
            setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
            textSize = 20f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(14)
            }
        })

        mainCard.addView(createSubtitle("That is about $minutes $minuteWord").apply {
            (layoutParams as LinearLayout.LayoutParams).topMargin = dp(6)
        })

        mainCard.addView(createButton("Do a 5 minute task", COLOR_ACCENT, null, COLOR_TEXT_PRIMARY).apply {
            (layoutParams as LinearLayout.LayoutParams).topMargin = dp(20)
            setOnClickListener {
                populateSoftTaskCard(taskCard, mainCard, output.surface)
                mainCard.visibility = View.GONE
                taskCard.visibility = View.VISIBLE
            }
        })

        mainCard.addView(createButton("Close Instagram", COLOR_SURFACE, COLOR_BORDER, COLOR_TEXT_PRIMARY).apply {
            (layoutParams as LinearLayout.LayoutParams).topMargin = dp(10)
            setOnClickListener {
                dismiss()
                service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_HOME)
            }
        })

        if (canGrace) {
            mainCard.addView(
                createButton(
                    "Give me 3 more $surfacePlural (once a day)",
                    COLOR_SURFACE,
                    COLOR_BORDER,
                    COLOR_TEXT_SECONDARY
                ).apply {
                    (layoutParams as LinearLayout.LayoutParams).topMargin = dp(10)
                    setOnClickListener {
                        if (LimitsRepository(service).useGrace(output.surface)) {
                            dismiss()
                            onStateChanged()
                        }
                    }
                }
            )
        }

        root.addView(mainCard)
        root.addView(taskCard)

        addOverlayView(
            wm,
            root,
            createOverlayParams(bounds.left, bounds.top, bounds.width(), bounds.height(), touchable = true)
        )
    }

    private fun populateSoftTaskCard(
        taskCard: LinearLayout,
        mainCard: LinearLayout,
        surface: SurfaceType
    ) {
        taskCard.removeAllViews()
        val topTask = TodoRepository(service).getPendingSorted().firstOrNull()
        val statusText = createStatusTextView()

        taskCard.addView(TextView(service).apply {
            text = "Focus task"
            setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
            textSize = 18f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        })

        if (topTask != null) {
            taskCard.addView(buildTaskBox(topTask).apply {
                (layoutParams as LinearLayout.LayoutParams).topMargin = dp(16)
            })
            taskCard.addView(statusText)
            taskCard.addView(createButton("Done", COLOR_ACCENT, null, COLOR_TEXT_PRIMARY).apply {
                (layoutParams as LinearLayout.LayoutParams).topMargin = dp(16)
                setOnClickListener {
                    handleTaskDone(surface, topTask, statusText)
                }
            })
        } else {
            taskCard.addView(createSubtitle("No tasks yet. Add one in Feedlock.").apply {
                (layoutParams as LinearLayout.LayoutParams).topMargin = dp(12)
            })
        }

        taskCard.addView(createButton("Back", COLOR_SURFACE, COLOR_BORDER, COLOR_TEXT_PRIMARY).apply {
            (layoutParams as LinearLayout.LayoutParams).topMargin = dp(10)
            setOnClickListener {
                taskCard.visibility = View.GONE
                mainCard.visibility = View.VISIBLE
            }
        })
    }

    // ---------- Hard ----------

    private fun showHard(output: EnforcerOutput, bounds: Rect) {
        val wm = windowManager ?: return
        val ledger = LimitsRepository(service).getTodayLedger().forSurface(output.surface) ?: SurfaceLedger()
        val topTask = TodoRepository(service).getPendingSorted().firstOrNull()

        val root = createCardBackdrop()
        val card = createCardContainer()

        val titleText = if (output.surface == SurfaceType.REELS) {
            "Reels locked until tomorrow"
        } else {
            "Posts locked until tomorrow"
        }
        val surfacePlural = surfaceWord(output.surface, 2)

        card.addView(TextView(service).apply {
            text = titleText
            setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
            textSize = 20f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
        })

        card.addView(createSubtitle("Complete one task to earn 3 more $surfacePlural").apply {
            (layoutParams as LinearLayout.LayoutParams).topMargin = dp(8)
        })

        val taskSection = LinearLayout(service).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(16)
            }
        }
        val statusText = createStatusTextView()
        val earnedSummary = createSubtitle(
            "Earned today: ${ledger.earnedUnlocks} of ${LimitsLogic.MAX_EARN_UNLOCKS_PER_DAY} allowed unlocks"
        ).apply {
            (layoutParams as LinearLayout.LayoutParams).topMargin = dp(12)
        }

        renderHardTaskSection(output.surface, topTask, taskSection, statusText, earnedSummary)

        card.addView(taskSection)
        card.addView(statusText)
        card.addView(earnedSummary)

        root.addView(card)

        addOverlayView(
            wm,
            root,
            createOverlayParams(bounds.left, bounds.top, bounds.width(), bounds.height(), touchable = true)
        )
    }

    private fun renderHardTaskSection(
        surface: SurfaceType,
        task: Todo?,
        section: LinearLayout,
        statusText: TextView,
        earnedSummary: TextView
    ) {
        section.removeAllViews()
        if (task == null) {
            section.addView(createSubtitle("No tasks yet. Add one in Feedlock."))
            return
        }

        section.addView(buildTaskBox(task))
        section.addView(createButton("Done", COLOR_ACCENT, null, COLOR_TEXT_PRIMARY).apply {
            (layoutParams as LinearLayout.LayoutParams).topMargin = dp(14)
            setOnClickListener {
                val earned = handleTaskDone(surface, task, statusText)
                if (!earned) {
                    val nextTask = TodoRepository(service).getPendingSorted().firstOrNull()
                    val updatedLedger =
                        LimitsRepository(service).getTodayLedger().forSurface(surface) ?: SurfaceLedger()
                    earnedSummary.text =
                        "Earned today: ${updatedLedger.earnedUnlocks} of ${LimitsLogic.MAX_EARN_UNLOCKS_PER_DAY} allowed unlocks"
                    renderHardTaskSection(surface, nextTask, section, statusText, earnedSummary)
                }
            }
        })
    }

    // ---------- Task completion & Earn ----------

    private fun handleTaskDone(
        surface: SurfaceType,
        task: Todo,
        statusText: TextView
    ): Boolean {
        try {
            TodoRepository(service).setDone(task.id, true)
            TodoScheduler.cancel(service, task.id)
            TodoScheduler.cancelNotification(service, task.id)
        } catch (_: Exception) {
            statusText.text = "Could not update task."
            statusText.visibility = View.VISIBLE
            return false
        }

        val (earned, reason) = LimitsRepository(service).tryEarnUnlock(
            surface = surface,
            taskId = task.id,
            taskCreatedAtMs = task.createdAt
        )
        if (earned) {
            dismiss()
            onStateChanged()
            return true
        }

        statusText.text = reason ?: "Could not earn unlock."
        statusText.visibility = View.VISIBLE
        onStateChanged()
        return false
    }

    // ---------- Bounds & WindowManager helpers ----------

    private fun resolveBounds(containerBounds: Rect?): Rect? {
        if (containerBounds != null && containerBounds.width() > 0 && containerBounds.height() > 0) {
            return Rect(containerBounds)
        }

        val wm = windowManager ?: return null
        val topReserve = dp(TOP_BAR_DP)
        val bottomReserve = dp(BOTTOM_BAR_DP)

        val rect = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val metrics = wm.currentWindowMetrics
            val insets = metrics.windowInsets.getInsetsIgnoringVisibility(WindowInsets.Type.systemBars())
            val full = metrics.bounds
            Rect(
                full.left + insets.left,
                full.top + insets.top + topReserve,
                full.right - insets.right,
                full.bottom - insets.bottom - bottomReserve
            )
        } else {
            val dm = service.resources.displayMetrics
            if (dm.widthPixels <= 0 || dm.heightPixels <= 0) return null
            Rect(
                0,
                statusBarHeightPx() + topReserve,
                dm.widthPixels,
                dm.heightPixels - navBarHeightPx() - bottomReserve
            )
        }

        return if (rect.width() > 0 && rect.height() > 0) rect else null
    }

    private fun statusBarHeightPx(): Int {
        val resId = service.resources.getIdentifier("status_bar_height", "dimen", "android")
        return if (resId > 0) service.resources.getDimensionPixelSize(resId) else 0
    }

    private fun navBarHeightPx(): Int {
        val resId = service.resources.getIdentifier("navigation_bar_height", "dimen", "android")
        return if (resId > 0) service.resources.getDimensionPixelSize(resId) else 0
    }

    private fun createOverlayParams(
        x: Int,
        y: Int,
        width: Int,
        height: Int,
        touchable: Boolean
    ): WindowManager.LayoutParams {
        var flags = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
        if (!touchable) {
            flags = flags or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
        }
        return WindowManager.LayoutParams(
            width,
            height,
            WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
            flags,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            this.x = x
            this.y = y
        }
    }

    private fun addOverlayView(
        wm: WindowManager,
        view: View,
        params: WindowManager.LayoutParams
    ) {
        try {
            wm.addView(view, params)
            activeViews.add(view)
        } catch (_: Exception) {
            // Fail open if WindowManager rejects the overlay.
        }
    }

    // ---------- View builders ----------

    private fun createCardBackdrop(): FrameLayout {
        return FrameLayout(service).apply {
            setBackgroundColor(Color.parseColor(COLOR_BACKGROUND))
            setPadding(dp(20), dp(20), dp(20), dp(20))
        }
    }

    private fun createCardContainer(): LinearLayout {
        return LinearLayout(service).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                gravity = Gravity.CENTER
            }
            background = GradientDrawable().apply {
                setColor(Color.parseColor(COLOR_SURFACE))
                setStroke(dp(1), Color.parseColor(COLOR_BORDER))
                cornerRadius = dp(14).toFloat()
            }
            setPadding(dp(20), dp(22), dp(20), dp(22))
        }
    }

    private fun buildTaskBox(task: Todo): LinearLayout {
        return LinearLayout(service).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
            background = GradientDrawable().apply {
                setColor(Color.parseColor(COLOR_BACKGROUND))
                setStroke(dp(1), Color.parseColor(COLOR_BORDER))
                cornerRadius = dp(10).toFloat()
            }
            setPadding(dp(14), dp(14), dp(14), dp(14))

            addView(TextView(service).apply {
                text = task.title
                setTextColor(Color.parseColor(COLOR_TEXT_PRIMARY))
                textSize = 16f
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                maxLines = 2
                ellipsize = TextUtils.TruncateAt.END
            })
        }
    }

    private fun createProgressBar(used: Int, limit: Int): ProgressBar {
        val safeLimit = limit.coerceAtLeast(1)
        val safeUsed = used.coerceIn(0, safeLimit)
        return ProgressBar(service, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = safeLimit
            progress = safeUsed
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                progressTintList = android.content.res.ColorStateList.valueOf(Color.parseColor(COLOR_ACCENT))
                progressBackgroundTintList =
                    android.content.res.ColorStateList.valueOf(Color.parseColor(COLOR_BORDER))
            }
        }
    }

    private fun createSubtitle(label: String): TextView {
        return TextView(service).apply {
            text = label
            setTextColor(Color.parseColor(COLOR_TEXT_SECONDARY))
            textSize = 14f
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
        }
    }

    private fun createStatusTextView(): TextView {
        return TextView(service).apply {
            setTextColor(Color.parseColor(COLOR_ACCENT))
            textSize = 13f
            gravity = Gravity.CENTER
            visibility = View.GONE
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                topMargin = dp(10)
            }
        }
    }

    private fun createButton(
        label: String,
        fillColor: String,
        borderColor: String?,
        textColor: String
    ): TextView {
        return TextView(service).apply {
            text = label
            setTextColor(Color.parseColor(textColor))
            textSize = 15f
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            )
            background = GradientDrawable().apply {
                setColor(Color.parseColor(fillColor))
                if (borderColor != null) {
                    setStroke(dp(1), Color.parseColor(borderColor))
                }
                cornerRadius = dp(8).toFloat()
            }
            setPadding(dp(18), dp(12), dp(18), dp(12))
        }
    }

    private fun todayScrollMinutes(): Long {
        return try {
            val today = StatsLogic.todayKey()
            StatsRepository(service).getDay(today).scrollMillis / 60_000L
        } catch (_: Exception) {
            0L
        }
    }

    private fun surfaceWord(surface: SurfaceType, count: Int): String {
        val singular = surface == SurfaceType.REELS
        return when {
            singular && count == 1 -> "reel"
            singular -> "reels"
            count == 1 -> "post"
            else -> "posts"
        }
    }

    private fun dp(value: Int): Int = (value * service.resources.displayMetrics.density).toInt()

    companion object {
        private const val TOP_BAR_DP = 56
        private const val BOTTOM_BAR_DP = 56

        private const val COLOR_BACKGROUND = "#EE0D0D0F"
        private const val COLOR_SURFACE = "#18181B"
        private const val COLOR_SURFACE_ALPHA = "#E618181B"
        private const val COLOR_BORDER = "#27272A"
        private const val COLOR_ACCENT = "#E5484D"
        private const val COLOR_TEXT_PRIMARY = "#F4F4F5"
        private const val COLOR_TEXT_SECONDARY = "#8A8A8E"
    }
}
