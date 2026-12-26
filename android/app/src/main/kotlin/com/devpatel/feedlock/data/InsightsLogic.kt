package com.devpatel.feedlock.data

import kotlin.math.roundToInt

data class InsightsSummary(
    val todayMinutes: Int,
    val goalMinutes: Int,
    val streakDays: Int,
    val timeSavedMinutes: Int?
) {
    fun toMap(): Map<String, Any?> = mapOf(
        "todayMinutes" to todayMinutes,
        "goalMinutes" to goalMinutes,
        "streakDays" to streakDays,
        "timeSavedMinutes" to timeSavedMinutes
    )
}

object InsightsLogic {
    const val MIN_TRACKED_DAYS_FOR_BASELINE = 3
    const val BASELINE_DAYS = 3
    const val TIME_SAVED_WINDOW_DAYS = 7

    /**
     * Computes dashboard insights from stored chronological [recentDays] ending at [todayKey].
     *
     * - [streakDays]: past focus days (stored record with `monitored == true` and scroll
     *   minutes <= [LimitSettings.dailyGoalMinutes]). Today does not count until it ends.
     *   Missing days and days before the first record are never focus days. One missed or
     *   over-goal day in any 7 consecutive days is a rest day (neither breaks nor adds);
     *   a second miss within 7 consecutive days breaks the streak.
     * - [timeSavedMinutes]: baseline is the average scroll minutes of the first 3 tracked
     *   days (`opens > 0 || scrollMillis > 0`). If fewer than 3 tracked days exist, returns
     *   `null`. Otherwise sums `max(0, baseline - actual)` over recorded days only within
     *   the last 7 calendar days ending on [todayKey] (starting from the first tracked day).
     */
    fun compute(
        recentDays: List<DayStats>,
        settings: LimitSettings,
        todayKey: String
    ): InsightsSummary {
        val goalMinutes = settings.dailyGoalMinutes.coerceIn(
            LimitSettings.MIN_DAILY_GOAL_MINUTES,
            LimitSettings.MAX_DAILY_GOAL_MINUTES
        )
        val recorded = recentDays
            .filter { it.dayKey <= todayKey && StatsLogic.isRecorded(it) }
            .sortedBy { it.dayKey }
        val todayStats = recorded.lastOrNull { it.dayKey == todayKey } ?: DayStats(dayKey = todayKey)
        val todayMinutes = toMinutes(todayStats.scrollMillis)

        val streakDays = computeStreak(recorded, goalMinutes, todayKey)

        val trackedDays = recorded.filter { it.opens > 0 || it.scrollMillis > 0L }
        val timeSavedMinutes = if (trackedDays.size < MIN_TRACKED_DAYS_FOR_BASELINE) {
            null
        } else {
            val baseline = trackedDays
                .take(BASELINE_DAYS)
                .map { toMinutes(it.scrollMillis) }
                .average()
                .roundToInt()
            val firstTrackedKey = trackedDays.first().dayKey
            val windowCutoff = StatsLogic.shiftDayKey(todayKey, -(TIME_SAVED_WINDOW_DAYS - 1))
                ?: firstTrackedKey
            val effectiveCutoff = if (windowCutoff > firstTrackedKey) windowCutoff else firstTrackedKey
            recorded
                .filter { it.dayKey >= effectiveCutoff }
                .sumOf { day -> maxOf(0, baseline - toMinutes(day.scrollMillis)) }
        }

        return InsightsSummary(
            todayMinutes = todayMinutes,
            goalMinutes = goalMinutes,
            streakDays = streakDays,
            timeSavedMinutes = timeSavedMinutes
        )
    }

    /**
     * Computes the streak over past recorded days strictly before [todayKey].
     */
    fun computeStreak(
        recordedDays: List<DayStats>,
        goalMinutes: Int,
        todayKey: String
    ): Int {
        val pastByKey = recordedDays
            .filter { it.dayKey < todayKey && StatsLogic.isRecorded(it) }
            .associateBy { it.dayKey }
        if (pastByKey.isEmpty()) return 0

        val firstKey = pastByKey.keys.minOrNull() ?: return 0
        var streak = 0
        var lastMissIndex: Int? = null
        var i = 0

        while (true) {
            val dayKey = StatsLogic.shiftDayKey(todayKey, -(i + 1)) ?: break
            if (dayKey < firstKey) break

            val record = pastByKey[dayKey]
            val isFocusDay = record != null &&
                record.monitored &&
                toMinutes(record.scrollMillis) <= goalMinutes

            if (isFocusDay) {
                streak++
            } else {
                val prevMiss = lastMissIndex
                if (prevMiss != null && (i - prevMiss) < TIME_SAVED_WINDOW_DAYS) {
                    break
                }
                lastMissIndex = i
            }
            i++
        }

        return streak
    }

    fun isFocusDay(day: DayStats?, goalMinutes: Int): Boolean =
        day != null && day.monitored && toMinutes(day.scrollMillis) <= goalMinutes

    private fun toMinutes(scrollMillis: Long): Int =
        (scrollMillis.coerceAtLeast(0L) / 60_000L).toInt()
}
