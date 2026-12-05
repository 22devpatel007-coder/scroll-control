package com.devpatel.feedlock.service

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import com.devpatel.feedlock.data.StatsRepository

/**
 * Counts Instagram reels and feed posts using scroll/view-id metadata only.
 * Never reads node text or content descriptions, and never logs UI content.
 */
class InstagramAccessibilityService : AccessibilityService() {

    companion object {
        private const val FLUSH_INTERVAL_MS = 5_000L
        private const val MAX_NODES_TO_SCAN = 64
    }

    private val detector = InstagramScreenDetector()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val statsRepository by lazy { StatsRepository(applicationContext) }

    private var pendingReels = 0
    private var pendingPosts = 0
    private var flushScheduled = false

    private val flushRunnable = Runnable { flushCounts() }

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
        } catch (_: Throwable) {
            // Never allow detector or node-inspection errors to crash the service.
        }
    }

    override fun onInterrupt() {
        flushCounts()
    }

    override fun onUnbind(intent: Intent?): Boolean {
        flushCounts()
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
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
