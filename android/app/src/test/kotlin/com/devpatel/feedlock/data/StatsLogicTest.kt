package com.devpatel.feedlock.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class StatsLogicTest {

    @Test
    fun testRecordOpenSessionReelsPostsTaskDone() {
        var stats = emptyMap<String, DayStats>()
        val day = "2026-04-10"

        stats = StatsLogic.recordOpen(stats, day)
        stats = StatsLogic.recordOpen(stats, day)
        stats = StatsLogic.recordSession(stats, day, 120_000L)
        stats = StatsLogic.recordSession(stats, day, 30_000L)
        stats = StatsLogic.addReels(stats, day, 5)
        stats = StatsLogic.addPosts(stats, day, 12)
        stats = StatsLogic.recordTaskDone(stats, day)
        stats = StatsLogic.recordTaskDone(stats, day)

        val recorded = stats[day]!!
        assertEquals(day, recorded.dayKey)
        assertEquals(2, recorded.opens)
        assertEquals(150_000L, recorded.scrollMillis)
        assertEquals(5, recorded.reels)
        assertEquals(12, recorded.posts)
        assertEquals(2, recorded.tasksDone)

        val asMap = recorded.toMap()
        assertEquals(day, asMap["dayKey"])
        assertEquals(2, asMap["opens"])
        assertEquals(150_000L, asMap["scrollMillis"])
        assertEquals(5, asMap["reels"])
        assertEquals(12, asMap["posts"])
        assertEquals(2, asMap["tasksDone"])
    }

    @Test
    fun testDayRolloverAtMidnight() {
        var stats = emptyMap<String, DayStats>()
        stats = StatsLogic.recordOpen(stats, "2026-04-10")
        stats = StatsLogic.recordSession(stats, "2026-04-10", 45_000L)

        // Next day after midnight rollover
        stats = StatsLogic.recordOpen(stats, "2026-04-11")
        stats = StatsLogic.recordSession(stats, "2026-04-11", 60_000L)

        assertEquals(2, stats.size)
        assertEquals(1, stats["2026-04-10"]?.opens)
        assertEquals(45_000L, stats["2026-04-10"]?.scrollMillis)
        assertEquals(1, stats["2026-04-11"]?.opens)
        assertEquals(60_000L, stats["2026-04-11"]?.scrollMillis)
    }

    @Test
    fun testNegativeAndHugeValuesClamped() {
        val day = "2026-04-10"
        var stats = emptyMap<String, DayStats>()

        // Negative values clamp to 0
        stats = StatsLogic.recordSession(stats, day, -5_000L)
        stats = StatsLogic.addReels(stats, day, -10)
        stats = StatsLogic.addPosts(stats, day, -1)

        assertEquals(0L, stats[day]?.scrollMillis)
        assertEquals(0, stats[day]?.reels)
        assertEquals(0, stats[day]?.posts)

        // Huge values clamp to max (24h for duration, 100_000 for counts)
        stats = StatsLogic.recordSession(stats, day, 999_999_999L)
        stats = StatsLogic.addReels(stats, day, 500_000)
        stats = StatsLogic.addPosts(stats, day, Int.MAX_VALUE)

        assertEquals(StatsLogic.MAX_DURATION_MS, stats[day]?.scrollMillis)
        assertEquals(StatsLogic.MAX_COUNT, stats[day]?.reels)
        assertEquals(StatsLogic.MAX_COUNT, stats[day]?.posts)

        // Additional increments stay clamped at max
        stats = StatsLogic.recordSession(stats, day, 10_000L)
        stats = StatsLogic.addReels(stats, day, 1)
        assertEquals(StatsLogic.MAX_DURATION_MS, stats[day]?.scrollMillis)
        assertEquals(StatsLogic.MAX_COUNT, stats[day]?.reels)
    }

    @Test
    fun testPruneToLast30Days() {
        val today = "2026-04-30"
        // 30 days inclusive of 2026-04-30 is 2026-04-01 through 2026-04-30
        val stats = mapOf(
            "2026-03-31" to DayStats("2026-03-31", opens = 3), // 31st day (should be pruned)
            "2026-04-01" to DayStats("2026-04-01", opens = 4), // 30th day (should be kept)
            "2026-04-15" to DayStats("2026-04-15", opens = 5),
            "2026-04-30" to DayStats("2026-04-30", opens = 6),
            "invalid-key" to DayStats("invalid-key", opens = 9) // invalid key (should be pruned)
        )

        val pruned = StatsLogic.pruneToRecentDays(stats, today, maxDays = 30)

        assertFalse(pruned.containsKey("2026-03-31"))
        assertFalse(pruned.containsKey("invalid-key"))
        assertTrue(pruned.containsKey("2026-04-01"))
        assertTrue(pruned.containsKey("2026-04-15"))
        assertTrue(pruned.containsKey("2026-04-30"))
        assertEquals(3, pruned.size)
    }

    @Test
    fun testGetRecentDaysFillsMissingWithZeros() {
        val stats = mapOf(
            "2026-04-08" to DayStats("2026-04-08", opens = 2, scrollMillis = 10_000L),
            "2026-04-10" to DayStats("2026-04-10", opens = 5, tasksDone = 3)
        )

        val recent = StatsLogic.getRecentDays(stats, "2026-04-10", 4)

        assertEquals(4, recent.size)
        assertEquals(DayStats("2026-04-07"), recent[0])
        assertEquals(DayStats("2026-04-08", opens = 2, scrollMillis = 10_000L), recent[1])
        assertEquals(DayStats("2026-04-09"), recent[2])
        assertEquals(DayStats("2026-04-10", opens = 5, tasksDone = 3), recent[3])
    }

    @Test
    fun testInvalidDayKeyHandling() {
        assertNull(StatsLogic.parseDayKey("not-a-date"))
        assertNull(StatsLogic.parseDayKey("2026-02-30"))
        assertNull(StatsLogic.parseDayKey("2026-04-10-extra"))
        assertNotNull(StatsLogic.parseDayKey("2026-04-10"))

        val initial = mapOf("2026-04-10" to DayStats("2026-04-10", opens = 1))
        val afterInvalidWrite = StatsLogic.recordOpen(initial, "bad-key")
        assertEquals(initial, afterInvalidWrite)

        assertTrue(StatsLogic.getRecentDays(initial, "bad-key", 7).isEmpty())
        assertTrue(StatsLogic.getRecentDays(initial, "2026-04-10", 0).isEmpty())
        assertTrue(StatsLogic.pruneToRecentDays(initial, "bad-key", 30).isEmpty())
    }
}
