package com.devpatel.feedlock.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ShareCardLogicTest {

    private fun day(
        key: String,
        minutes: Int,
        opens: Int = 1,
        tasksDone: Int = 0,
        monitored: Boolean = true
    ): DayStats = DayStats(
        dayKey = key,
        opens = opens,
        scrollMillis = minutes * 60_000L,
        tasksDone = tasksDone,
        monitored = monitored
    )

    private fun projectWithSteps(
        id: String,
        title: String,
        doneCount: Int,
        totalCount: Int
    ): Project {
        val steps = (0 until totalCount).map { index ->
            ProjectStep(
                id = "$id-s$index",
                text = "Secret step $index",
                done = index < doneCount
            )
        }
        return Project(
            id = id,
            title = title,
            status = Project.STATUS_BUILDING,
            steps = steps
        )
    }

    @Test
    fun sharePeriodFromWireAcceptsValidAndRejectsInvalid() {
        assertEquals(SharePeriod.DAILY, SharePeriod.fromWire("daily"))
        assertEquals(SharePeriod.WEEKLY, SharePeriod.fromWire("weekly"))
        assertEquals(SharePeriod.MONTHLY, SharePeriod.fromWire("monthly"))
        assertNull(SharePeriod.fromWire(null))
        assertNull(SharePeriod.fromWire(""))
        assertNull(SharePeriod.fromWire("yearly"))
        assertNull(SharePeriod.fromWire("DAILY"))
    }

    @Test
    fun noRecordsReturnsDefaultsAndEmptyWindowForAllPeriods() {
        val settings = LimitSettings(dailyGoalMinutes = 45)
        for (period in SharePeriod.values()) {
            val data = ShareCardLogic.compute(
                recordedDays = emptyList(),
                settings = settings,
                projectData = ProjectData(),
                bestLevel = 1,
                todayKey = "2026-04-10",
                period = period
            )

            assertEquals(0, data.streak)
            assertNull(data.savedMinutes)
            assertNull(data.usedMinutes)
            assertEquals(0, data.focusDays)
            assertEquals(period.dayCount, data.days.size)
            assertTrue(data.days.all { it.used == null && !it.focus })
            assertEquals(45, data.reference)
            assertEquals(0, data.tasksDone)
            assertNull(data.stepsDone)
            assertNull(data.stepsTotal)
            assertEquals(1, data.level)
        }
    }

    @Test
    fun todayIsStrictlyExcludedFromDailyWeeklyAndMonthlyPeriods() {
        val settings = LimitSettings(dailyGoalMinutes = 30)
        // 14 recorded days: 2026-04-01 .. 2026-04-14 (baseline first 7 = 60)
        // Today (2026-04-14) has 5 min (huge saving + focus + 9 tasks) and must be excluded from period stats
        val records = listOf(
            day("2026-04-01", minutes = 60),
            day("2026-04-02", minutes = 60),
            day("2026-04-03", minutes = 60),
            day("2026-04-04", minutes = 60),
            day("2026-04-05", minutes = 60),
            day("2026-04-06", minutes = 60),
            day("2026-04-07", minutes = 60),
            day("2026-04-08", minutes = 20, tasksDone = 1),
            day("2026-04-09", minutes = 25, tasksDone = 1),
            day("2026-04-10", minutes = 30, tasksDone = 1),
            day("2026-04-11", minutes = 35, tasksDone = 1),
            day("2026-04-12", minutes = 15, tasksDone = 1),
            day("2026-04-13", minutes = 10, tasksDone = 2), // yesterday
            day("2026-04-14", minutes = 5, tasksDone = 9)   // today (excluded!)
        )

        val daily = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-14",
            period = SharePeriod.DAILY
        )
        assertEquals(listOf(ShareCardDay(used = 10, focus = true)), daily.days)
        assertEquals(10, daily.usedMinutes)
        assertEquals(1, daily.focusDays)
        assertEquals(2, daily.tasksDone)
        assertEquals(50, daily.savedMinutes) // 60 - 10 (yesterday only)

        val weekly = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-14",
            period = SharePeriod.WEEKLY
        )
        // Window: 2026-04-07 .. 2026-04-13
        assertEquals(7, weekly.days.size)
        assertEquals(ShareCardDay(used = 60, focus = false), weekly.days[0])
        assertEquals(ShareCardDay(used = 10, focus = true), weekly.days[6])
        assertNull(weekly.usedMinutes)
        assertEquals(5, weekly.focusDays) // 08, 09, 10, 12, 13
        assertEquals(7, weekly.tasksDone) // 1+1+1+1+1+2
        // Saved over 07..13 vs 60: 0 + 40 + 35 + 30 + 25 + 45 + 50 = 225
        assertEquals(225, weekly.savedMinutes)

        val monthly = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-14",
            period = SharePeriod.MONTHLY
        )
        // Window: 2026-03-15 .. 2026-04-13 (30 completed days)
        assertEquals(30, monthly.days.size)
        assertEquals(ShareCardDay(used = null, focus = false), monthly.days[0])
        assertEquals(ShareCardDay(used = 10, focus = true), monthly.days[29])
        assertNull(monthly.usedMinutes)
        assertEquals(5, monthly.focusDays)
        assertEquals(7, monthly.tasksDone)
        assertEquals(225, monthly.savedMinutes)
    }

    @Test
    fun dailyPeriodReturnsYesterdayUsedMinutesOrNull() {
        val settings = LimitSettings(dailyGoalMinutes = 30)
        val yesterdayMissing = ShareCardLogic.compute(
            recordedDays = listOf(day("2026-04-10", minutes = 15)),
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-10",
            period = SharePeriod.DAILY
        )
        assertEquals(listOf(ShareCardDay(used = null, focus = false)), yesterdayMissing.days)
        assertNull(yesterdayMissing.usedMinutes)

        val yesterdayZero = ShareCardLogic.compute(
            recordedDays = listOf(day("2026-04-09", minutes = 0, opens = 0, monitored = true)),
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-10",
            period = SharePeriod.DAILY
        )
        assertEquals(listOf(ShareCardDay(used = 0, focus = true)), yesterdayZero.days)
        assertEquals(0, yesterdayZero.usedMinutes)
    }

    @Test
    fun fewerThanFourteenRecordedDaysHasNullSavedAndUsesBaselineOrGoalReference() {
        val settings = LimitSettings(dailyGoalMinutes = 30)
        // Window for WEEKLY ending before 2026-04-10 is 2026-04-03 .. 2026-04-09
        val sixRecords = listOf(
            day("2026-04-04", minutes = 20), // focus (<=30)
            day("2026-04-05", minutes = 30), // focus (==30)
            day("2026-04-06", minutes = 35), // over goal
            day("2026-04-07", minutes = 0, opens = 0, tasksDone = 1, monitored = false), // unmonitored
            day("2026-04-09", minutes = 10), // focus
            day("2026-04-10", minutes = 25)  // today (excluded from window)
        )

        val underSeven = ShareCardLogic.compute(
            recordedDays = sixRecords,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-10"
        )
        assertNull(underSeven.savedMinutes)
        assertNull(underSeven.usedMinutes)
        assertEquals(30, underSeven.reference)
        assertEquals(3, underSeven.focusDays)
        assertEquals(7, underSeven.days.size)
        assertEquals(ShareCardDay(used = null, focus = false), underSeven.days[0]) // 04-03
        assertEquals(ShareCardDay(used = 20, focus = true), underSeven.days[1])   // 04-04
        assertEquals(ShareCardDay(used = 30, focus = true), underSeven.days[2])   // 04-05
        assertEquals(ShareCardDay(used = 35, focus = false), underSeven.days[3])  // 04-06
        assertEquals(ShareCardDay(used = 0, focus = false), underSeven.days[4])   // 04-07
        assertEquals(ShareCardDay(used = null, focus = false), underSeven.days[5]) // 04-08
        assertEquals(ShareCardDay(used = 10, focus = true), underSeven.days[6])   // 04-09
        // Level: 3 * 3 + 1 = 10 -> 1 + 1 = 2
        assertEquals(2, underSeven.level)

        val withStoredBaseline = ShareCardLogic.compute(
            recordedDays = sixRecords,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-10",
            storedBaseline = 55
        )
        assertEquals(55, withStoredBaseline.reference)
        assertNull(withStoredBaseline.savedMinutes)

        // 7 records -> computed baseline becomes reference, savedMinutes still null (<14)
        val sevenRecords = sixRecords + day("2026-04-03", minutes = 45)
        // Sorted minutes: 45, 20, 30, 35, 0, 10, 25 -> avg 165/7 = 23.57 -> 24
        val atSeven = ShareCardLogic.compute(
            recordedDays = sevenRecords,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-10"
        )
        assertEquals(24, atSeven.reference)
        assertNull(atSeven.savedMinutes)
    }

    @Test
    fun fourteenPlusDaysWithPositiveSavedComputesBaselineAndNetSaved() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        // 14 days: 2026-04-01 .. 2026-04-14
        // First 7 recorded days: 60, 80, 60, 80, 60, 80, 60 -> avg = 480 / 7 = 68.57 -> 69
        // Completed WEEKLY window for today=2026-04-14 is 2026-04-07 .. 2026-04-13:
        // 60, 50, 50, 79, 40, 69, 30
        // Net saved vs 69: (9) + (19) + (19) + (-10) + (29) + (0) + (39) = 105
        val records = listOf(
            day("2026-04-01", minutes = 60),
            day("2026-04-02", minutes = 80),
            day("2026-04-03", minutes = 60),
            day("2026-04-04", minutes = 80),
            day("2026-04-05", minutes = 60),
            day("2026-04-06", minutes = 80),
            day("2026-04-07", minutes = 60),
            day("2026-04-08", minutes = 50),
            day("2026-04-09", minutes = 50),
            day("2026-04-10", minutes = 79),
            day("2026-04-11", minutes = 40),
            day("2026-04-12", minutes = 69),
            day("2026-04-13", minutes = 30),
            day("2026-04-14", minutes = 120) // today (excluded from window)
        )

        val data = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-14"
        )

        assertEquals(69, data.reference)
        assertEquals(105, data.savedMinutes)
        // Focus days in 04-07 .. 04-13 (goal 60): 07(60), 08(50), 09(50), 11(40), 13(30) = 5
        assertEquals(5, data.focusDays)
        // Streak over past days strictly before 2026-04-14:
        // 04-13(30 ok), 04-12(69 miss), 04-11(40 ok), 04-10(79 miss -> 2nd miss within 7 days, breaks) => 2
        assertEquals(2, data.streak)
    }

    @Test
    fun fourteenPlusDaysWithNonPositiveSavedReturnsNullSavedAndBaselineReference() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        // First 7 days all 40 -> baseline 40
        // Window 2026-04-07 .. 2026-04-13: 40, 60, 50, 40, 30, 40, 40 -> 0 - 20 - 10 + 0 + 10 + 0 + 0 = -20
        val records = listOf(
            day("2026-04-01", minutes = 40),
            day("2026-04-02", minutes = 40),
            day("2026-04-03", minutes = 40),
            day("2026-04-04", minutes = 40),
            day("2026-04-05", minutes = 40),
            day("2026-04-06", minutes = 40),
            day("2026-04-07", minutes = 40),
            day("2026-04-08", minutes = 60),
            day("2026-04-09", minutes = 50),
            day("2026-04-10", minutes = 40),
            day("2026-04-11", minutes = 30),
            day("2026-04-12", minutes = 40),
            day("2026-04-13", minutes = 40),
            day("2026-04-14", minutes = 0) // today excluded
        )

        val negative = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-14"
        )
        assertEquals(40, negative.reference)
        assertNull(negative.savedMinutes)

        // Exact 0 saved -> null
        val zeroRecords = (1..14).map { d ->
            day("2026-04-%02d".format(d), minutes = 40)
        }
        val zeroSaved = ShareCardLogic.compute(
            recordedDays = zeroRecords,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-14"
        )
        assertEquals(40, zeroSaved.reference)
        assertNull(zeroSaved.savedMinutes)
    }

    @Test
    fun storedBaselineOverridesFirstSevenCalculationAfterPruning() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        // Simulated pruned history: remaining first 7 days all 20 min (avg 20),
        // while original stored baseline was 50 min.
        val records = (1..14).map { d ->
            day("2026-04-%02d".format(d), minutes = 20)
        }

        val data = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-14",
            period = SharePeriod.WEEKLY,
            storedBaseline = 50
        )
        assertEquals(50, data.reference)
        assertEquals(7 * 30, data.savedMinutes)
    }

    @Test
    fun computeInitialBaselineReturnsNullUnderSevenAndRoundedAverageAtSevenPlus() {
        val sixDays = (1..6).map { d -> day("2026-04-%02d".format(d), minutes = 60) }
        assertNull(ShareCardLogic.computeInitialBaseline(emptyList(), "2026-04-10"))
        assertNull(ShareCardLogic.computeInitialBaseline(sixDays, "2026-04-10"))
        assertNull(ShareCardLogic.computeInitialBaseline(sixDays + day("2026-04-11", 90), "2026-04-10"))
        assertNull(ShareCardLogic.computeInitialBaseline(sixDays + day("2026-04-07", 90), "invalid-date"))

        // 7th day unrecorded is ignored
        val withUnrecorded = sixDays + DayStats(dayKey = "2026-04-07", monitored = false)
        assertNull(ShareCardLogic.computeInitialBaseline(withUnrecorded, "2026-04-10"))

        // First 7 minutes: 60, 80, 60, 80, 60, 80, 60 -> avg 68.57 -> 69
        // Later days (8th..10th) ignored for baseline
        val tenDays = listOf(
            day("2026-04-01", 60),
            day("2026-04-02", 80),
            day("2026-04-03", 60),
            day("2026-04-04", 80),
            day("2026-04-05", 60),
            day("2026-04-06", 80),
            day("2026-04-07", 60),
            day("2026-04-08", 10),
            day("2026-04-09", 10),
            day("2026-04-10", 10)
        )
        assertEquals(69, ShareCardLogic.computeInitialBaseline(tenDays, "2026-04-10"))
    }

    @Test
    fun monthlyPeriodCoversThirtyCompletedDaysOldestToNewest() {
        val settings = LimitSettings(dailyGoalMinutes = 30)
        // today = 2026-05-01 -> 30 completed days are 2026-04-01 .. 2026-04-30
        val records = mutableListOf(
            day("2026-03-31", minutes = 50, tasksDone = 5) // outside window
        )
        for (d in 1..30) {
            val mins = if (d % 2 == 0) 20 else 40
            records.add(day("2026-04-%02d".format(d), minutes = mins, tasksDone = 1))
        }
        records.add(day("2026-05-01", minutes = 5, tasksDone = 9)) // today excluded

        val data = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-05-01",
            period = SharePeriod.MONTHLY
        )
        assertEquals(30, data.days.size)
        assertEquals(ShareCardDay(used = 40, focus = false), data.days[0])  // 2026-04-01
        assertEquals(ShareCardDay(used = 20, focus = true), data.days[29])  // 2026-04-30
        assertEquals(15, data.focusDays)
        assertEquals(30, data.tasksDone)
        assertNull(data.usedMinutes)
        // Baseline from first 7 recorded days: 03-31(50), 04-01(40), 04-02(20), 04-03(40), 04-04(20), 04-05(40), 04-06(20)
        // avg = 230 / 7 = 32.857 -> 33
        assertEquals(33, data.reference)
        // Saved over 30 days (15 at 40 -> -7, 15 at 20 -> +13): 15 * 6 = 90
        assertEquals(90, data.savedMinutes)
    }

    @Test
    fun activeProjectStepsIncludedOnlyWhenActiveProjectHasSteps() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        val withSteps = projectWithSteps("p1", "Secret App Name", doneCount = 4, totalCount = 6)
        val emptySteps = projectWithSteps("p2", "Empty App", doneCount = 0, totalCount = 0)
        val records = listOf(
            day("2026-04-08", minutes = 20, tasksDone = 2),
            day("2026-04-09", minutes = 20, tasksDone = 1),
            day("2026-04-10", minutes = 20, tasksDone = 0) // today excluded from focusDays
        )

        // Active with steps: focusDays = 2 -> 6 pts + 3 tasks + 4 steps = 13 -> level 2
        val activeWithSteps = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(activeId = "p1", projects = listOf(withSteps, emptySteps)),
            bestLevel = 1,
            todayKey = "2026-04-10"
        )
        assertEquals(4, activeWithSteps.stepsDone)
        assertEquals(6, activeWithSteps.stepsTotal)
        assertEquals(2, activeWithSteps.level)
        val serialized = activeWithSteps.toMap().toString()
        assertFalse(serialized.contains("Secret App Name"))
        assertFalse(serialized.contains("Secret step"))

        // Active with zero steps: null/null, level = 1 + (6 + 3) / 10 = 1
        val activeEmpty = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(activeId = "p2", projects = listOf(withSteps, emptySteps)),
            bestLevel = 1,
            todayKey = "2026-04-10"
        )
        assertNull(activeEmpty.stepsDone)
        assertNull(activeEmpty.stepsTotal)
        assertEquals(1, activeEmpty.level)

        // No active project: null/null
        val noActive = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(activeId = null, projects = listOf(withSteps)),
            bestLevel = 1,
            todayKey = "2026-04-10"
        )
        assertNull(noActive.stepsDone)
        assertNull(noActive.stepsTotal)
        assertEquals(1, noActive.level)
    }

    @Test
    fun levelUsesRetainedTasksAndBestLevelNeverDrops() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        // Old day outside 7-day completed window (2026-04-03 .. 2026-04-09)
        val records = listOf(
            day("2026-03-20", minutes = 10, tasksDone = 8),
            day("2026-04-08", minutes = 20, tasksDone = 2),
            day("2026-04-09", minutes = 20, tasksDone = 1),
            day("2026-04-10", minutes = 20, tasksDone = 4) // today excluded from tasksDone, included in retained
        )

        // Card tasksDone = completed 7-day window only: 2 + 1 = 3
        // Level points = 3 * 2 (focusDays) + 15 (retainedTasksDone = 8+2+1+4) + 0 = 21 -> level 3
        val computed = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-10"
        )
        assertEquals(3, computed.tasksDone)
        assertEquals(3, computed.level)

        // Stored bestLevel 5 never drops even when computed level is 3
        val keptBest = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 5,
            todayKey = "2026-04-10"
        )
        assertEquals(5, keptBest.level)
    }

    @Test
    fun invalidOrMissingDaysProduceNullUsedAndFalseFocus() {
        val settings = LimitSettings(dailyGoalMinutes = 60)
        val records = listOf(
            day("2026-04-03", minutes = 20),
            day("2026-04-09", minutes = 15),
            day("2026-04-10", minutes = 10, tasksDone = 5),  // today excluded
            day("2026-04-11", minutes = 5, tasksDone = 10)   // future day ignored
        )

        val missingData = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-10"
        )
        assertEquals(7, missingData.days.size)
        assertEquals(ShareCardDay(used = 20, focus = true), missingData.days[0])
        for (i in 1..5) {
            assertEquals(ShareCardDay(used = null, focus = false), missingData.days[i])
        }
        assertEquals(ShareCardDay(used = 15, focus = true), missingData.days[6])
        assertEquals(2, missingData.focusDays)
        assertEquals(0, missingData.tasksDone)

        val invalidTodayData = ShareCardLogic.compute(
            recordedDays = records,
            settings = settings,
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "invalid-date"
        )
        assertEquals(7, invalidTodayData.days.size)
        assertTrue(invalidTodayData.days.all { it.used == null && !it.focus })
        assertEquals(0, invalidTodayData.focusDays)
        assertEquals(0, invalidTodayData.tasksDone)
        assertEquals(0, invalidTodayData.streak)
    }

    @Test
    fun oldStoredJsonWithoutMonitoredCountsAsMonitored() {
        val legacyDay = StatsLogic.parseStoredDay(
            dayKey = "2026-04-09",
            opens = 2,
            scrollMillis = 20 * 60_000L,
            reels = 3,
            posts = 1,
            tasksDone = 1,
            hasMonitored = false,
            monitored = false
        )
        assertTrue(legacyDay.monitored)

        val data = ShareCardLogic.compute(
            recordedDays = listOf(legacyDay),
            settings = LimitSettings(dailyGoalMinutes = 30),
            projectData = ProjectData(),
            bestLevel = 1,
            todayKey = "2026-04-10",
            period = SharePeriod.DAILY
        )
        assertEquals(listOf(ShareCardDay(used = 20, focus = true)), data.days)
        assertEquals(1, data.focusDays)
        assertEquals(1, data.streak)
        assertEquals(20, data.usedMinutes)
        assertEquals(1, data.tasksDone)
    }
}
