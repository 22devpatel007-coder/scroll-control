package com.devpatel.feedlock.service

import org.junit.Assert.assertEquals
import org.junit.Test

class InstagramScreenDetectorTest {

    private val reelsViewId = InstagramScreenDetector.REELS_VIEW_IDS.first()
    private val feedViewId = InstagramScreenDetector.FEED_VIEW_IDS.first()

    private fun snapshot(
        packageName: String = InstagramScreenDetector.INSTAGRAM_PACKAGE,
        viewIds: Set<String> = emptySet(),
        fromIndex: Int = -1,
        toIndex: Int = -1,
        itemCount: Int = 20,
        eventTimeElapsedMs: Long = 1_000L
    ) = ScreenSnapshot(
        packageName = packageName,
        viewIds = viewIds,
        scrollClassName = "androidx.recyclerview.widget.RecyclerView",
        fromIndex = fromIndex,
        toIndex = toIndex,
        itemCount = itemCount,
        eventTimeElapsedMs = eventTimeElapsedMs
    )

    @Test
    fun nonInstagramPackageIsIgnored() {
        val detector = InstagramScreenDetector()

        val result = detector.onEvent(
            snapshot(
                packageName = "com.android.launcher",
                viewIds = setOf(reelsViewId, feedViewId),
                fromIndex = 0,
                toIndex = 1,
                eventTimeElapsedMs = 1_000L
            )
        )

        assertEquals(DetectionResult(0, 0), result)
    }

    @Test
    fun reelsCountIncrementsOnIndexAdvance() {
        val detector = InstagramScreenDetector()

        assertEquals(
            DetectionResult(reelsDelta = 1, postsDelta = 0),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(reelsViewId),
                    fromIndex = 0,
                    toIndex = 0,
                    eventTimeElapsedMs = 1_000L
                )
            )
        )
        assertEquals(
            DetectionResult(reelsDelta = 1, postsDelta = 0),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(reelsViewId),
                    fromIndex = 1,
                    toIndex = 1,
                    eventTimeElapsedMs = 1_800L
                )
            )
        )
        assertEquals(
            DetectionResult(reelsDelta = 1, postsDelta = 0),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(reelsViewId),
                    fromIndex = 2,
                    toIndex = 2,
                    eventTimeElapsedMs = 2_600L
                )
            )
        )
    }

    @Test
    fun postsCountIncrementsOnIndexAdvance() {
        val detector = InstagramScreenDetector()

        assertEquals(
            DetectionResult(reelsDelta = 0, postsDelta = 1),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(feedViewId),
                    fromIndex = 0,
                    toIndex = 1,
                    eventTimeElapsedMs = 1_000L
                )
            )
        )
        assertEquals(
            DetectionResult(reelsDelta = 0, postsDelta = 1),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(feedViewId),
                    fromIndex = 1,
                    toIndex = 2,
                    eventTimeElapsedMs = 1_700L
                )
            )
        )
    }

    @Test
    fun debounceSuppressesCountsWithin700ms() {
        val detector = InstagramScreenDetector()

        assertEquals(
            DetectionResult(reelsDelta = 1, postsDelta = 0),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(reelsViewId),
                    fromIndex = 0,
                    toIndex = 0,
                    eventTimeElapsedMs = 1_000L
                )
            )
        )
        // 699ms later: debounced
        assertEquals(
            DetectionResult(reelsDelta = 0, postsDelta = 0),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(reelsViewId),
                    fromIndex = 1,
                    toIndex = 1,
                    eventTimeElapsedMs = 1_699L
                )
            )
        )
        // 700ms after the first count (1_700ms): counted
        assertEquals(
            DetectionResult(reelsDelta = 1, postsDelta = 0),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(reelsViewId),
                    fromIndex = 2,
                    toIndex = 2,
                    eventTimeElapsedMs = 1_700L
                )
            )
        )
    }

    @Test
    fun sameIndexIsDeduped() {
        val detector = InstagramScreenDetector()

        assertEquals(
            DetectionResult(reelsDelta = 0, postsDelta = 1),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(feedViewId),
                    fromIndex = 0,
                    toIndex = 2,
                    eventTimeElapsedMs = 1_000L
                )
            )
        )
        // Same toIndex repeated well after 700ms
        assertEquals(
            DetectionResult(reelsDelta = 0, postsDelta = 0),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(feedViewId),
                    fromIndex = 1,
                    toIndex = 2,
                    eventTimeElapsedMs = 2_500L
                )
            )
        )
    }

    @Test
    fun scrollingBackUpDoesNotDoubleCount() {
        val detector = InstagramScreenDetector()

        assertEquals(
            DetectionResult(reelsDelta = 1, postsDelta = 0),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(reelsViewId),
                    fromIndex = 0,
                    toIndex = 0,
                    eventTimeElapsedMs = 1_000L
                )
            )
        )
        assertEquals(
            DetectionResult(reelsDelta = 1, postsDelta = 0),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(reelsViewId),
                    fromIndex = 1,
                    toIndex = 1,
                    eventTimeElapsedMs = 2_000L
                )
            )
        )
        assertEquals(
            DetectionResult(reelsDelta = 1, postsDelta = 0),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(reelsViewId),
                    fromIndex = 2,
                    toIndex = 2,
                    eventTimeElapsedMs = 3_000L
                )
            )
        )

        // Scroll back up to index 1, then back down to already-seen index 2
        assertEquals(
            DetectionResult(reelsDelta = 0, postsDelta = 0),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(reelsViewId),
                    fromIndex = 1,
                    toIndex = 1,
                    eventTimeElapsedMs = 4_000L
                )
            )
        )
        assertEquals(
            DetectionResult(reelsDelta = 0, postsDelta = 0),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(reelsViewId),
                    fromIndex = 2,
                    toIndex = 2,
                    eventTimeElapsedMs = 5_000L
                )
            )
        )

        // Advancing past maxSeenIndex (index 3) counts again
        assertEquals(
            DetectionResult(reelsDelta = 1, postsDelta = 0),
            detector.onEvent(
                snapshot(
                    viewIds = setOf(reelsViewId),
                    fromIndex = 3,
                    toIndex = 3,
                    eventTimeElapsedMs = 6_000L
                )
            )
        )
    }
}
