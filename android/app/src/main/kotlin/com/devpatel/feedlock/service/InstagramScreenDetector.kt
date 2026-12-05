package com.devpatel.feedlock.service

import com.devpatel.feedlock.data.SurfaceType

/**
 * Lightweight, Android-free snapshot of an accessibility event for unit-testable detection.
 */
data class ScreenSnapshot(
    val packageName: String,
    val viewIds: Set<String>,
    val scrollClassName: String?,
    val fromIndex: Int,
    val toIndex: Int,
    val itemCount: Int,
    val eventTimeElapsedMs: Long
)

/**
 * Incremental counts detected from a single [ScreenSnapshot].
 */
data class DetectionResult(
    val reelsDelta: Int = 0,
    val postsDelta: Int = 0
)

/**
 * Pure Kotlin detector for Instagram Reels and Feed post scroll progression.
 *
 * View IDs can change across Instagram app updates; keep all Instagram-specific
 * resource IDs in the single constants block below (verified via Layout Inspector
 * or `uiautomator dump` on a real device).
 */
class InstagramScreenDetector {

    companion object {
        const val INSTAGRAM_PACKAGE = "com.instagram.android"
        const val MIN_COUNT_GAP_MS = 700L

        val REELS_VIEW_IDS: Set<String> = setOf(
            "com.instagram.android:id/clips_viewer_view_pager",
            "com.instagram.android:id/clips_video_container",
            "com.instagram.android:id/reel_viewer_root"
        )

        val FEED_VIEW_IDS: Set<String> = setOf(
            "com.instagram.android:id/feed_recycler_view",
            "com.instagram.android:id/recycler_view",
            "android:id/list"
        )
    }

    private enum class ScreenMode {
        NONE,
        REELS,
        FEED
    }

    private class CounterState {
        var maxSeenIndex: Int = -1
        var lastCountAtMs: Long? = null

        fun reset() {
            maxSeenIndex = -1
        }

        fun onIndex(index: Int, eventTimeElapsedMs: Long): Int {
            if (index < 0 || index <= maxSeenIndex) {
                return 0
            }
            maxSeenIndex = index
            val previousCountAt = lastCountAtMs
            if (previousCountAt != null && (eventTimeElapsedMs - previousCountAt) < MIN_COUNT_GAP_MS) {
                return 0
            }
            lastCountAtMs = eventTimeElapsedMs
            return 1
        }
    }

    private var currentMode: ScreenMode = ScreenMode.NONE
    private val reelCounter = CounterState()
    private val postCounter = CounterState()

    val currentSurface: SurfaceType
        get() = when (currentMode) {
            ScreenMode.REELS -> SurfaceType.REELS
            ScreenMode.FEED -> SurfaceType.FEED
            ScreenMode.NONE -> SurfaceType.UNKNOWN
        }

    fun onEvent(snapshot: ScreenSnapshot): DetectionResult {
        if (snapshot.packageName != INSTAGRAM_PACKAGE) {
            resetAll()
            return DetectionResult()
        }

        val inReels = snapshot.viewIds.any { it in REELS_VIEW_IDS }
        val inFeed = !inReels && snapshot.viewIds.any { it in FEED_VIEW_IDS }

        val effectiveIndex = if (snapshot.toIndex >= 0) snapshot.toIndex else snapshot.fromIndex

        return when {
            inReels -> {
                if (currentMode != ScreenMode.REELS) {
                    currentMode = ScreenMode.REELS
                    postCounter.reset()
                }
                DetectionResult(
                    reelsDelta = reelCounter.onIndex(effectiveIndex, snapshot.eventTimeElapsedMs)
                )
            }
            inFeed -> {
                if (currentMode != ScreenMode.FEED) {
                    currentMode = ScreenMode.FEED
                    reelCounter.reset()
                }
                DetectionResult(
                    postsDelta = postCounter.onIndex(effectiveIndex, snapshot.eventTimeElapsedMs)
                )
            }
            else -> DetectionResult()
        }
    }

    private fun resetAll() {
        currentMode = ScreenMode.NONE
        reelCounter.reset()
        postCounter.reset()
    }
}
