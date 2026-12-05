package com.devpatel.feedlock.service

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.graphics.Rect
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import com.devpatel.feedlock.data.LimitsLogic
import com.devpatel.feedlock.data.LimitsRepository
import com.devpatel.feedlock.data.PrefsRepository
import com.devpatel.feedlock.data.StatsLogic
import com.devpatel.feedlock.data.StatsRepository
import com.devpatel.feedlock.data.SurfaceType

/**
 * Counts Instagram reels and feed posts using scroll/view-id metadata only.
 * Never reads node text or content descriptions, and never logs UI content.
 */
class InstagramAccessibilityService : AccessibilityService() {

    companion object {
        private const val FLUSH_INTERVAL_MS = 5_000L
        private const val ENFORCER_TICK_MS = 1_000L
        private const val MAX_NODES_TO_SCAN = 64
    }

    private val detector = InstagramScreenDetector()
    private val enforcer = LimitEnforcer()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val statsRepository by lazy { StatsRepository(applicationContext) }
    private val limitsRepository by lazy { LimitsRepository(applicationContext) }
    private val prefsRepository by lazy { PrefsRepository(applicationContext) }
    private val overlayController by lazy {
        LimitOverlayController(this) {
            refreshEnforcerOverlay(SystemClock.elapsedRealtime(), null)
        }
    }

    private var pendingReels = 0
    private var pendingPosts = 0
    private var flushScheduled = false
    private var tickScheduled = false
    private var enforcerInitialized = false
    private var lastContainerBounds: Rect? = null

    private val flushRunnable = Runnable { flushCounts() }
    private val tickRunnable = Runnable { onEnforcerTick() }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        try {
            val packageName = event.packageName?.toString() ?: return
            val elapsedMs = SystemClock.elapsedRealtime()

            if (packageName != InstagramScreenDetector.INSTAGRAM_PACKAGE) {
                detector.onEvent(
                    ScreenSnapshot(
                        packageName = packageName,
                        viewIds = emptySet(),
                        scrollClassName = null,
                        fromIndex = -1,
                        toIndex = -1,
                        itemCount = -1,
                        eventTimeElapsedMs = elapsedMs
                    )
                )
                handleNonInstagramSurface(elapsedMs)
                return
            }

            val viewIds = collectSnapshotViewIds(event)
            val result = detector.onEvent(
                ScreenSnapshot(
                    packageName = packageName,
                    viewIds = viewIds,
                    scrollClassName = event.className?.toString(),
                    fromIndex = event.fromIndex,
                    toIndex = event.toIndex,
                    itemCount = event.itemCount,
                    eventTimeElapsedMs = elapsedMs
                )
            )

            if (result.reelsDelta > 0 || result.postsDelta > 0) {
                pendingReels += result.reelsDelta
                pendingPosts += result.postsDelta
                scheduleFlushIfNeeded()
            }

            handleEnforcerUpdate(
                surface = detector.currentSurface,
                counted = result.reelsDelta > 0 || result.postsDelta > 0,
                elapsedMs = elapsedMs
            )
        } catch (_: Throwable) {
            // Never allow detector or node-inspection errors to crash the service.
        }
    }

    override fun onInterrupt() {
        stopEnforcerTick()
        overlayController.dismiss()
        flushCounts()
    }

    override fun onUnbind(intent: Intent?): Boolean {
        stopEnforcerTick()
        overlayController.dismiss()
        flushCounts()
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        stopEnforcerTick()
        overlayController.dismiss()
        flushCounts()
        super.onDestroy()
    }

    private fun scheduleFlushIfNeeded() {
        if (!flushScheduled && (pendingReels > 0 || pendingPosts > 0)) {
            flushScheduled = true
            mainHandler.postDelayed(flushRunnable, FLUSH_INTERVAL_MS)
        }
    }

    private fun flushCounts() {
        mainHandler.removeCallbacks(flushRunnable)
        flushScheduled = false
        val reelsToFlush = pendingReels
        val postsToFlush = pendingPosts
        pendingReels = 0
        pendingPosts = 0

        if (reelsToFlush > 0) {
            statsRepository.addReels(reelsToFlush)
        }
        if (postsToFlush > 0) {
            statsRepository.addPosts(postsToFlush)
        }
    }

    private fun ensureEnforcerSynced() {
        val today = StatsLogic.todayKey()
        if (!enforcerInitialized) {
            enforcerInitialized = true
            val dayStats = statsRepository.getDay(today)
            enforcer.syncFromStorage(
                todayKey = today,
                persistedReels = dayStats.reels + pendingReels,
                persistedPosts = dayStats.posts + pendingPosts,
                settings = limitsRepository.getSettings(),
                ledger = limitsRepository.getTodayLedger()
            )
            return
        }
        val activeDay = LimitsLogic.resolveDayKey(enforcer.currentDayKey, today)
        if (activeDay != enforcer.currentDayKey) {
            enforcer.onDayRollover(
                newDayKey = activeDay,
                settings = limitsRepository.getSettings(),
                freshLedger = limitsRepository.getTodayLedger()
            )
        }
    }

    private fun handleNonInstagramSurface(elapsedMs: Long) {
        try {
            stopEnforcerTick()
            overlayController.dismiss()
            if (enforcerInitialized) {
                enforcer.onSurfaceChanged(
                    surface = SurfaceType.UNKNOWN,
                    nowElapsedMs = elapsedMs,
                    isCooldownActive = prefsRepository.isCooldownActive(),
                    settings = limitsRepository.getSettings(),
                    ledger = limitsRepository.getTodayLedger()
                )
            }
        } catch (_: Throwable) {
        }
    }

    private fun handleEnforcerUpdate(surface: SurfaceType, counted: Boolean, elapsedMs: Long) {
        try {
            ensureEnforcerSynced()
            val settings = limitsRepository.getSettings()
            val ledger = limitsRepository.getTodayLedger()
            val cooldown = prefsRepository.isCooldownActive()
            val bounds = if (surface != SurfaceType.UNKNOWN) findContainerBounds(surface) else null
            if (bounds != null) {
                lastContainerBounds = bounds
            }

            var output = enforcer.onSurfaceChanged(surface, elapsedMs, cooldown, settings, ledger)
            if (counted) {
                output = enforcer.onItemCounted(surface, elapsedMs, cooldown, settings, ledger)
            }
            applyEnforcerOutput(output, bounds ?: lastContainerBounds)
            if (surface != SurfaceType.UNKNOWN && !cooldown) {
                scheduleEnforcerTick()
            } else {
                stopEnforcerTick()
            }
        } catch (_: Throwable) {
        }
    }

    private fun refreshEnforcerOverlay(elapsedMs: Long, bounds: Rect?) {
        try {
            ensureEnforcerSynced()
            val output = enforcer.onTick(
                nowElapsedMs = elapsedMs,
                isCooldownActive = prefsRepository.isCooldownActive(),
                settings = limitsRepository.getSettings(),
                ledger = limitsRepository.getTodayLedger()
            )
            applyEnforcerOutput(output, bounds ?: lastContainerBounds)
        } catch (_: Throwable) {
        }
    }

    private fun onEnforcerTick() {
        tickScheduled = false
        try {
            refreshEnforcerOverlay(SystemClock.elapsedRealtime(), null)
            if (enforcer.currentSurface != SurfaceType.UNKNOWN && !prefsRepository.isCooldownActive()) {
                scheduleEnforcerTick()
            }
        } catch (_: Throwable) {
        }
    }

    private fun applyEnforcerOutput(output: EnforcerOutput, bounds: Rect?) {
        overlayController.render(output, bounds)
        if (output.shouldNavigateBackOnReelsHardLock && !prefsRepository.isCooldownActive()) {
            performGlobalAction(GLOBAL_ACTION_BACK)
        }
    }

    private fun scheduleEnforcerTick() {
        if (!tickScheduled) {
            tickScheduled = true
            mainHandler.postDelayed(tickRunnable, ENFORCER_TICK_MS)
        }
    }

    private fun stopEnforcerTick() {
        mainHandler.removeCallbacks(tickRunnable)
        tickScheduled = false
    }

    private fun findContainerBounds(surface: SurfaceType): Rect? {
        val root = rootInActiveWindow ?: return null
        val targetIds = when (surface) {
            SurfaceType.REELS -> InstagramScreenDetector.REELS_VIEW_IDS
            SurfaceType.FEED -> InstagramScreenDetector.FEED_VIEW_IDS
            SurfaceType.UNKNOWN -> return null
        }
        try {
            val queue = ArrayDeque<AccessibilityNodeInfo>()
            queue.add(root)
            var visited = 0
            while (queue.isNotEmpty() && visited < MAX_NODES_TO_SCAN) {
                val node = queue.removeFirst()
                visited++
                val viewId = node.viewIdResourceName
                if (viewId != null && viewId in targetIds) {
                    val rect = Rect()
                    node.getBoundsInScreen(rect)
                    if (!rect.isEmpty) {
                        if (node !== root) {
                            @Suppress("DEPRECATION")
                            node.recycle()
                        }
                        while (queue.isNotEmpty()) {
                            val rem = queue.removeFirst()
                            if (rem !== root) {
                                @Suppress("DEPRECATION")
                                rem.recycle()
                            }
                        }
                        return rect
                    }
                }
                for (i in 0 until node.childCount) {
                    node.getChild(i)?.let { queue.add(it) }
                }
                if (node !== root) {
                    @Suppress("DEPRECATION")
                    node.recycle()
                }
            }
            while (queue.isNotEmpty()) {
                val rem = queue.removeFirst()
                if (rem !== root) {
                    @Suppress("DEPRECATION")
                    rem.recycle()
                }
            }
        } finally {
            @Suppress("DEPRECATION")
            root.recycle()
        }
        return null
    }

    private fun collectSnapshotViewIds(event: AccessibilityEvent): Set<String> {
        val ids = HashSet<String>()
        val source = event.source
        if (source != null) {
            try {
                source.viewIdResourceName?.let { ids.add(it) }
                collectNodeViewIds(source, ids)
            } finally {
                @Suppress("DEPRECATION")
                source.recycle()
            }
        }

        val root = rootInActiveWindow
        if (root != null) {
            try {
                collectNodeViewIds(root, ids)
            } finally {
                @Suppress("DEPRECATION")
                root.recycle()
            }
        }
        return ids
    }

    private fun collectNodeViewIds(root: AccessibilityNodeInfo, out: MutableSet<String>) {
        val queue = ArrayDeque<AccessibilityNodeInfo>()
        queue.add(root)
        var visited = 0
        while (queue.isNotEmpty() && visited < MAX_NODES_TO_SCAN) {
            val node = queue.removeFirst()
            visited++
            node.viewIdResourceName?.let { out.add(it) }
            val childCount = node.childCount
            for (i in 0 until childCount) {
                val child = node.getChild(i)
                if (child != null) {
                    queue.add(child)
                }
            }
            if (node !== root) {
                @Suppress("DEPRECATION")
                node.recycle()
            }
        }
        while (queue.isNotEmpty()) {
            val remaining = queue.removeFirst()
            if (remaining !== root) {
                @Suppress("DEPRECATION")
                remaining.recycle()
            }
        }
    }
}
