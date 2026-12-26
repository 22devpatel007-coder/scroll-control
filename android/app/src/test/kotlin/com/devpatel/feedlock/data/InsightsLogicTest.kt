package com.devpatel.feedlock.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class InsightsLogicTest {

    private fun day(
        key: String,
        minutes: Int,
        opens: Int = 1,
        monitored: Boolean = true
    ): DayStats =
        DayStats(
            dayKey = key,
            opens = opens,
            scrollMillis = minutes * 60_000L,
            monitored = monitored
        )

    @Test
    fun testZeroDataReturnsNullTimeSavedAndOneDayStreak() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        val summary = InsightsLogic.compute(emptyList(), settings, "2026-04-10")

        assertEquals(0, summary.todayMinutes)
        assertEquals(60, summary.goalMinutes)
        assertEquals(0, summary.streakDays)
        assertNull(summary.timeSavedMinutes)
    }

    @Test
    fun testFewerThanThreeTrackedDaysReturnsNullTimeSaved() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        val recent = listOf(
            day("2026-04-08", minutes = 0, opens = 0),
            day("2026-04-09", minutes = 40, opens = 2),
            day("2026-04-10", minutes = 25, opens = 1)
        )
        val summary = InsightsLogic.compute(recent, settings, "2026-04-10")

        assertNull(summary.timeSavedMinutes)
        assertEquals(25, summary.todayMinutes)
        // Today (2026-04-10) does not count until it ends.
        assertEquals(2, summary.streakDays)
    }

    @Test
    fun testStreakResetsWhenTodayOrPastDayExceedsGoal() {
        val settings = LimitSettings(dailyGoalMinutes = 30)
        val recent = listOf(
            day("2026-04-07", minutes = 20),
            day("2026-04-08", minutes = 45), // single rest day in 7
            day("2026-04-09", minutes = 25),
            day("2026-04-10", minutes = 15)
        )
        val summary = InsightsLogic.compute(recent, settings, "2026-04-10")
        assertEquals(2, summary.streakDays)

        val brokenToday = listOf(
            day("2026-04-09", minutes = 20),
            day("2026-04-10", minutes = 35) // today does not end streak or add to it
        )
        val summaryBroken = InsightsLogic.compute(brokenToday, settings, "2026-04-10")
        assertEquals(1, summaryBroken.streakDays)
    }

    @Test
    fun testTimeSavedComputedFromFirstThreeTrackedDaysBaseline() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        // First 3 tracked days: 60, 90, 60 -> baseline = 70 min
        // Day 4: 40 min -> saved 30
        // Day 5: 80 min -> saved 0 (clamped)
        // Total saved over last 7 days = (70-60) + (70-90 -> 0) + (70-60) + (70-40) + (70-80 -> 0) = 10 + 0 + 10 + 30 + 0 = 50
        val recent = listOf(
            day("2026-04-05", minutes = 0, opens = 0), // pre-tracking day, ignored for baseline
            day("2026-04-06", minutes = 60),
            day("2026-04-07", minutes = 90),
            day("2026-04-08", minutes = 60),
            day("2026-04-09", minutes = 40),
            day("2026-04-10", minutes = 80)
        )
        val summary = InsightsLogic.compute(recent, settings, "2026-04-10")
        assertEquals(50, summary.timeSavedMinutes)
        assertEquals(80, summary.todayMinutes)
        // 04-05, 04-06, 04-08, 04-09 focus (04-07 is single rest day)
        assertEquals(4, summary.streakDays)
    }

    @Test
    fun testNoUsageHistoryZeroFilledDoesNotProduceLargeStreak() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        // Reproduces what StatsRepository.getRecent(60) previously fed into InsightsLogic.compute
        val zeroFilled = StatsLogic.getRecentDays(emptyMap(), "2026-04-10", 60)
        val summary = InsightsLogic.compute(zeroFilled, settings, "2026-04-10")

        assertEquals(0, summary.streakDays)
        assertNull(summary.timeSavedMinutes)
    }

    @Test
    fun testOneDayOnlyTodayDoesNotCountUntilDayEnds() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        val onlyToday = listOf(day("2026-04-10", minutes = 10))
        assertEquals(0, InsightsLogic.compute(onlyToday, settings, "2026-04-10").streakDays)
        // After date change, yesterday becomes a focus day.
        assertEquals(1, InsightsLogic.compute(onlyToday, settings, "2026-04-11").streakDays)
    }

    @Test
    fun testGapCountsAsRestDayAndTwoGapsBreakStreak() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        val oneGap = listOf(
            day("2026-04-07", minutes = 20),
            // 2026-04-08 missing -> single rest day
            day("2026-04-09", minutes = 20)
        )
        assertEquals(2, InsightsLogic.compute(oneGap, settings, "2026-04-10").streakDays)

        val twoGaps = listOf(
            day("2026-04-06", minutes = 20),
            // 2026-04-07 and 2026-04-08 missing -> second miss breaks streak
            day("2026-04-09", minutes = 20)
        )
        assertEquals(1, InsightsLogic.compute(twoGaps, settings, "2026-04-10").streakDays)
    }

    @Test
    fun testOneRestDayPerSevenConsecutiveDays() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        // Two misses 7 days apart (04-02 and 04-09): only 1 miss in any 7-day window.
        val spacedMisses = listOf(
            day("2026-04-01", minutes = 20),
            day("2026-04-02", minutes = 90), // rest day
            day("2026-04-03", minutes = 20),
            day("2026-04-04", minutes = 20),
            day("2026-04-05", minutes = 20),
            day("2026-04-06", minutes = 20),
            day("2026-04-07", minutes = 20),
            day("2026-04-08", minutes = 20),
            day("2026-04-09", minutes = 90), // rest day (yesterday)
            day("2026-04-10", minutes = 20)
        )
        assertEquals(8, InsightsLogic.compute(spacedMisses, settings, "2026-04-11").streakDays)

        // Two misses 6 days apart (04-03 and 04-09): both inside 7 consecutive days -> breaks.
        val closeMisses = listOf(
            day("2026-04-02", minutes = 20),
            day("2026-04-03", minutes = 90),
            day("2026-04-04", minutes = 20),
            day("2026-04-05", minutes = 20),
            day("2026-04-06", minutes = 20),
            day("2026-04-07", minutes = 20),
            day("2026-04-08", minutes = 20),
            day("2026-04-09", minutes = 90),
            day("2026-04-10", minutes = 20)
        )
        assertEquals(6, InsightsLogic.compute(closeMisses, settings, "2026-04-11").streakDays)
    }

    @Test
    fun testOverGoalAndUnmonitoredDaysDoNotCount() {
        val settings = LimitSettings(dailyGoalMinutes = 30)
        val records = listOf(
            day("2026-04-07", minutes = 40), // over goal
            day("2026-04-08", minutes = 0, opens = 0, monitored = false), // unmonitored
            day("2026-04-09", minutes = 30) // exact goal counts
        )
        assertEquals(1, InsightsLogic.compute(records, settings, "2026-04-10").streakDays)
    }

    @Test
    fun testOldStoredRecordWithoutMonitoredFlagCountsAsMonitored() {
        val oldRecord = StatsLogic.parseStoredDay(
            dayKey = "2026-04-09",
            opens = 1,
            scrollMillis = 20 * 60_000L,
            reels = 0,
            posts = 0,
            tasksDone = 0,
            hasMonitored = false,
            monitored = true
        )
        val explicitUnmonitored = StatsLogic.parseStoredDay(
            dayKey = "2026-04-08",
            opens = 0,
            scrollMillis = 0L,
            reels = 0,
            posts = 0,
            tasksDone = 0,
            hasMonitored = true,
            monitored = false
        )
        assertEquals(true, oldRecord.monitored)
        assertEquals(false, explicitUnmonitored.monitored)

        val settings = LimitSettings(dailyGoalMinutes = 60)
        val summary = InsightsLogic.compute(
            listOf(explicitUnmonitored, oldRecord),
            settings,
            "2026-04-10"
        )
        assertEquals(1, summary.streakDays)
    }

    @Test
    fun testTimeSavedUsesRecordedDaysOnly() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        // Baseline from first 3 tracked days: 60, 60, 60 -> 60 min
        // Missing days (04-05, 04-06, 04-07) must NOT contribute 60 min saved each!
        val records = listOf(
            day("2026-04-01", minutes = 60),
            day("2026-04-02", minutes = 60),
            day("2026-04-03", minutes = 60),
            day("2026-04-08", minutes = 40), // saved 20
            day("2026-04-09", minutes = 50), // saved 10
            day("2026-04-10", minutes = 60)  // saved 0
        )
        val summary = InsightsLogic.compute(records, settings, "2026-04-10")
        assertEquals(30, summary.timeSavedMinutes)
    }
}
