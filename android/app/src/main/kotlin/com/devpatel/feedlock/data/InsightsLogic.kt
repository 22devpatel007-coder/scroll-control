package com.devpatel.feedlock.data

import kotlin.math.roundToInt

data class InsightsSummary(
    val todayMinutes: Int,
    val goalMinutes: Int,
    val streakDays: Int,
    val timeSavedMinutes: Int?,
    val reelsUsed: Int,
    val reelsLimit: Int,
    val postsUsed: Int,
    val postsLimit: Int
) {
    fun toMap(): Map<String, Any?> = mapOf(
        "todayMinutes" to todayMinutes,
        "goalMinutes" to goalMinutes,
        "streakDays" to streakDays,
        "timeSavedMinutes" to timeSavedMinutes,
        "reelsUsed" to reelsUsed,
        "reelsLimit" to reelsLimit,
        "postsUsed" to postsUsed,
        "postsLimit" to postsLimit
    )
}

object InsightsLogic {
    const val MIN_TRACKED_DAYS_FOR_BASELINE = 3
    const val BASELINE_DAYS = 3
    const val TIME_SAVED_WINDOW_DAYS = 7

    /**
     * Computes dashboard insights from chronological [recentDays] ending at [todayKey].
     *
     * - [streakDays]: consecutive past days at or under [LimitSettings.dailyGoalMinutes],
     *   plus today if today's scroll minutes are also at or under the goal.
     * - [timeSavedMinutes]: baseline is the average scroll minutes of the first 3 tracked
     *   days (`opens > 0 || scrollMillis > 0`). If fewer than 3 tracked days exist, returns
     *   `null` so the UI can show "Collecting data". Otherwise sums `max(0, baseline - actual)`
     *   over the last 7 days (starting from the first tracked day).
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
        val ordered = recentDays.filter { it.dayKey <= todayKey }.sortedBy { it.dayKey }
        val todayStats = ordered.lastOrNull { it.dayKey == todayKey } ?: DayStats(dayKey = todayKey)
        val todayMinutes = toMinutes(todayStats.scrollMillis)

        val pastDays = ordered.filter { it.dayKey < todayKey }
        var pastStreak = 0
        for (i in pastDays.indices.reversed()) {
            if (toMinutes(pastDays[i].scrollMillis) <= goalMinutes) {
                pastStreak++
            } else {
                break
            }
        }
        val streakDays = if (todayMinutes <= goalMinutes) pastStreak + 1 else 0

        val trackedDays = ordered.filter { it.opens > 0 || it.scrollMillis > 0L }
        val timeSavedMinutes = if (trackedDays.size < MIN_TRACKED_DAYS_FOR_BASELINE) {
            null
        } else {
            val baseline = trackedDays
                .take(BASELINE_DAYS)
                .map { toMinutes(it.scrollMillis) }
                .average()
                .roundToInt()
            val firstTrackedKey = trackedDays.first().dayKey
            ordered
                .takeLast(TIME_SAVED_WINDOW_DAYS)
                .filter { it.dayKey >= firstTrackedKey }
                .sumOf { day -> maxOf(0, baseline - toMinutes(day.scrollMillis)) }
        }

        return InsightsSummary(
            todayMinutes = todayMinutes,
            goalMinutes = goalMinutes,
            streakDays = streakDays,
            timeSavedMinutes = timeSavedMinutes,
            reelsUsed = todayStats.reels,
            reelsLimit = settings.reels.limit,
            postsUsed = todayStats.posts,
            postsLimit = settings.posts.limit
        )
    }

    private fun toMinutes(scrollMillis: Long): Int =
        (scrollMillis.coerceAtLeast(0L) / 60_000L).toInt()
}
