package com.devpatel.feedlock.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class InsightsLogicTest {

    private fun day(key: String, minutes: Int, opens: Int = 1, reels: Int = 0, posts: Int = 0): DayStats =
        DayStats(
            dayKey = key,
            opens = opens,
            scrollMillis = minutes * 60_000L,
            reels = reels,
            posts = posts
        )

    @Test
    fun testZeroDataReturnsNullTimeSavedAndOneDayStreak() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        val summary = InsightsLogic.compute(emptyList(), settings, "2026-04-10")

        assertEquals(0, summary.todayMinutes)
        assertEquals(60, summary.goalMinutes)
        assertEquals(1, summary.streakDays)
        assertNull(summary.timeSavedMinutes)
        assertEquals(0, summary.reelsUsed)
        assertEquals(10, summary.reelsLimit)
        assertEquals(0, summary.postsUsed)
        assertEquals(30, summary.postsLimit)
    }

    @Test
    fun testFewerThanThreeTrackedDaysReturnsNullTimeSaved() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        val recent = listOf(
            day("2026-04-08", minutes = 0, opens = 0),
            day("2026-04-09", minutes = 40, opens = 2),
            day("2026-04-10", minutes = 25, opens = 1, reels = 4, posts = 9)
        )
        val summary = InsightsLogic.compute(recent, settings, "2026-04-10")

        assertNull(summary.timeSavedMinutes)
        assertEquals(25, summary.todayMinutes)
        assertEquals(4, summary.reelsUsed)
        assertEquals(9, summary.postsUsed)
        assertEquals(3, summary.streakDays)
    }

    @Test
    fun testStreakResetsWhenTodayOrPastDayExceedsGoal() {
        val settings = LimitSettings(dailyGoalMinutes = 30)
        val recent = listOf(
            day("2026-04-07", minutes = 20),
            day("2026-04-08", minutes = 45), // broke streak
            day("2026-04-09", minutes = 25),
            day("2026-04-10", minutes = 15)
        )
        val summary = InsightsLogic.compute(recent, settings, "2026-04-10")
        assertEquals(2, summary.streakDays)

        val brokenToday = listOf(
            day("2026-04-09", minutes = 20),
            day("2026-04-10", minutes = 35) // over goal today
        )
        val summaryBroken = InsightsLogic.compute(brokenToday, settings, "2026-04-10")
        assertEquals(0, summaryBroken.streakDays)
    }

    @Test
    fun testTimeSavedComputedFromFirstThreeTrackedDaysBaseline() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        // First 3 tracked days: 60, 90, 60 -> baseline = 70 min
        // Day 4: 40 min -> saved 30
        // Day 5: 80 min -> saved 0 (clamped)
        // Total saved over last 7 days = (70-60) + (70-90 -> 0) + (70-60) + (70-40) + (70-80 -> 0) = 10 + 0 + 10 + 30 + 0 = 50
        val recent = listOf(
            day("2026-04-05", minutes = 0, opens = 0), // pre-tracking day, ignored
            day("2026-04-06", minutes = 60),
            day("2026-04-07", minutes = 90),
            day("2026-04-08", minutes = 60),
            day("2026-04-09", minutes = 40),
            day("2026-04-10", minutes = 80)
        )
        val summary = InsightsLogic.compute(recent, settings, "2026-04-10")
        assertEquals(50, summary.timeSavedMinutes)
        assertEquals(80, summary.todayMinutes)
        assertEquals(0, summary.streakDays)
    }
}
