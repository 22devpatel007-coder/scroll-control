package com.devpatel.feedlock.data

import java.text.ParseException
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

data class DayStats(
    val dayKey: String,
    val opens: Int = 0,
    val scrollMillis: Long = 0L,
    val reels: Int = 0,
    val posts: Int = 0,
    val tasksDone: Int = 0,
    val monitored: Boolean = false
) {
    fun toMap(): Map<String, Any> = mapOf(
        "dayKey" to dayKey,
        "opens" to opens,
        "scrollMillis" to scrollMillis,
        "reels" to reels,
        "posts" to posts,
        "tasksDone" to tasksDone,
        "monitored" to monitored
    )
}

object StatsLogic {
    const val MAX_DURATION_MS = 86_400_000L
    const val MAX_COUNT = 100_000
    const val RETENTION_DAYS = 60
    private const val DAY_KEY_PATTERN = "yyyy-MM-dd"

    fun clampDuration(durationMs: Long): Long =
        durationMs.coerceIn(0L, MAX_DURATION_MS)

    fun clampCount(count: Int): Int =
        count.coerceIn(0, MAX_COUNT)

    fun formatDayKey(date: Date): String =
        newDateFormat().format(date)

    fun todayKey(nowMillis: Long = System.currentTimeMillis()): String =
        formatDayKey(Date(nowMillis))

    fun parseDayKey(dayKey: String): Date? {
        if (dayKey.length != DAY_KEY_PATTERN.length) return null
        val format = newDateFormat()
        return try {
            val parsed = format.parse(dayKey) ?: return null
            if (format.format(parsed) == dayKey) parsed else null
        } catch (_: ParseException) {
            null
        }
    }

    fun recordOpen(map: Map<String, DayStats>, dayKey: String): Map<String, DayStats> =
        updateDay(map, dayKey) { current ->
            current.copy(opens = clampCount(current.opens + 1), monitored = true)
        }

    fun recordSession(
        map: Map<String, DayStats>,
        dayKey: String,
        durationMs: Long
    ): Map<String, DayStats> {
        val clampedDelta = clampDuration(durationMs)
        return updateDay(map, dayKey) { current ->
            val currentClamped = clampDuration(current.scrollMillis)
            current.copy(
                scrollMillis = clampDuration(currentClamped + clampedDelta),
                monitored = true
            )
        }
    }

    fun recordMonitored(map: Map<String, DayStats>, dayKey: String): Map<String, DayStats> =
        updateDay(map, dayKey) { current ->
            current.copy(monitored = true)
        }

    fun isRecorded(day: DayStats): Boolean =
        day.monitored || day.opens > 0 || day.scrollMillis > 0L || day.tasksDone > 0

    /**
     * Parses a stored day record while preserving compatibility with old JSON
     * entries that have no `monitored` field (they count as monitored).
     */
    fun parseStoredDay(
        dayKey: String,
        opens: Int,
        scrollMillis: Long,
        reels: Int,
        posts: Int,
        tasksDone: Int,
        hasMonitored: Boolean,
        monitored: Boolean
    ): DayStats = DayStats(
        dayKey = dayKey,
        opens = clampCount(opens),
        scrollMillis = clampDuration(scrollMillis),
        reels = clampCount(reels),
        posts = clampCount(posts),
        tasksDone = clampCount(tasksDone),
        monitored = if (hasMonitored) monitored else true
    )

    fun shiftDayKey(dayKey: String, deltaDays: Int): String? {
        val anchorDate = parseDayKey(dayKey) ?: return null
        return shiftDayKey(anchorDate, deltaDays)
    }

    fun addReels(map: Map<String, DayStats>, dayKey: String, n: Int): Map<String, DayStats> {
        val clampedDelta = clampCount(n)
        return updateDay(map, dayKey) { current ->
            val currentClamped = clampCount(current.reels)
            current.copy(reels = clampCount(currentClamped + clampedDelta))
        }
    }

    fun addPosts(map: Map<String, DayStats>, dayKey: String, n: Int): Map<String, DayStats> {
        val clampedDelta = clampCount(n)
        return updateDay(map, dayKey) { current ->
            val currentClamped = clampCount(current.posts)
            current.copy(posts = clampCount(currentClamped + clampedDelta))
        }
    }

    fun recordTaskDone(map: Map<String, DayStats>, dayKey: String): Map<String, DayStats> =
        updateDay(map, dayKey) { current ->
            current.copy(tasksDone = clampCount(current.tasksDone + 1))
        }

    /**
     * Retains only entries within the last [maxDays] days (inclusive of [todayKey]),
     * dropping older entries and any unparseable day keys.
     */
    fun pruneToRecentDays(
        map: Map<String, DayStats>,
        todayKey: String,
        maxDays: Int = RETENTION_DAYS
    ): Map<String, DayStats> {
        if (maxDays <= 0) return emptyMap()
        val todayDate = parseDayKey(todayKey) ?: return emptyMap()
        val cutoffKey = shiftDayKey(todayDate, -(maxDays - 1))
        return map.filterKeys { key ->
            parseDayKey(key) != null && key >= cutoffKey
        }
    }

    /**
     * Returns [DayStats] for the last [days] days ending on [todayKey] in chronological order
     * (oldest to newest), filling missing days with zeroed [DayStats].
     */
    fun getRecentDays(
        map: Map<String, DayStats>,
        todayKey: String,
        days: Int
    ): List<DayStats> {
        if (days <= 0) return emptyList()
        val todayDate = parseDayKey(todayKey) ?: return emptyList()
        val result = ArrayList<DayStats>(days)
        for (offset in (days - 1) downTo 0) {
            val key = shiftDayKey(todayDate, -offset)
            result.add(map[key] ?: DayStats(dayKey = key))
        }
        return result
    }

    private inline fun updateDay(
        map: Map<String, DayStats>,
        dayKey: String,
        transform: (DayStats) -> DayStats
    ): Map<String, DayStats> {
        if (parseDayKey(dayKey) == null) return map
        val existing = map[dayKey] ?: DayStats(dayKey = dayKey)
        val updated = map.toMutableMap()
        updated[dayKey] = transform(existing)
        return updated
    }

    private fun shiftDayKey(anchorDate: Date, deltaDays: Int): String {
        val cal = Calendar.getInstance(Locale.US).apply {
            time = anchorDate
            set(Calendar.HOUR_OF_DAY, 12)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            add(Calendar.DAY_OF_YEAR, deltaDays)
        }
        return formatDayKey(cal.time)
    }

    private fun newDateFormat(): SimpleDateFormat =
        SimpleDateFormat(DAY_KEY_PATTERN, Locale.US).apply {
            isLenient = false
        }
}
