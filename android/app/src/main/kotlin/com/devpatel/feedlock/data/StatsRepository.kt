package com.devpatel.feedlock.data

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONObject

/**
 * Persists daily usage and task-completion stats in a dedicated SharedPreferences file
 * (`feedlock_stats`), separate from `feedlock_prefs`.
 */
class StatsRepository(private val prefs: SharedPreferences) {

    constructor(context: Context) : this(
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    )

    companion object {
        const val PREFS_NAME = "feedlock_stats"
        const val KEY_STATS_JSON = "stats_json"
    }

    @Synchronized
    fun recordOpen() {
        val today = StatsLogic.todayKey()
        val updated = StatsLogic.recordOpen(loadStats(), today)
        saveStats(updated, today)
    }

    /**
     * Adds [durationMs] to the current local day's scroll duration.
     * A session crossing midnight is attributed to the day it is recorded.
     */
    @Synchronized
    fun recordSession(durationMs: Long) {
        val today = StatsLogic.todayKey()
        val updated = StatsLogic.recordSession(loadStats(), today, durationMs)
        saveStats(updated, today)
    }

    @Synchronized
    fun addReels(n: Int) {
        val today = StatsLogic.todayKey()
        val updated = StatsLogic.addReels(loadStats(), today, n)
        saveStats(updated, today)
    }

    @Synchronized
    fun addPosts(n: Int) {
        val today = StatsLogic.todayKey()
        val updated = StatsLogic.addPosts(loadStats(), today, n)
        saveStats(updated, today)
    }

    @Synchronized
    fun recordTaskDone() {
        val today = StatsLogic.todayKey()
        val updated = StatsLogic.recordTaskDone(loadStats(), today)
        saveStats(updated, today)
    }

    @Synchronized
    fun recordMonitored() {
        val today = StatsLogic.todayKey()
        val updated = StatsLogic.recordMonitored(loadStats(), today)
        saveStats(updated, today)
    }

    @Synchronized
    fun getDay(dayKey: String): DayStats {
        return loadStats()[dayKey] ?: DayStats(dayKey = dayKey)
    }

    /**
     * Returns only stored [DayStats] entries in chronological order (oldest to newest),
     * with no zero-filled missing days.
     */
    @Synchronized
    fun getRecorded(): List<DayStats> {
        return loadStats().values.sortedBy { it.dayKey }
    }

    @Synchronized
    fun getAllMap(): Map<String, DayStats> {
        return loadStats()
    }

    /**
     * Returns [DayStats] for the last [days] days ending today in chronological order,
     * filling missing days with zeroed [DayStats].
     */
    @Synchronized
    fun getRecent(days: Int): List<DayStats> {
        val today = StatsLogic.todayKey()
        return StatsLogic.getRecentDays(loadStats(), today, days)
    }

    private fun loadStats(): Map<String, DayStats> {
        val jsonString = prefs.getString(KEY_STATS_JSON, null)
        if (jsonString.isNullOrBlank()) return emptyMap()

        return try {
            val root = JSONObject(jsonString)
            val result = mutableMapOf<String, DayStats>()
            val keys = root.keys()
            while (keys.hasNext()) {
                val dayKey = keys.next()
                if (StatsLogic.parseDayKey(dayKey) == null) continue
                val dayObj = root.optJSONObject(dayKey) ?: continue
                result[dayKey] = StatsLogic.parseStoredDay(
                    dayKey = dayKey,
                    opens = dayObj.optInt("opens", 0),
                    scrollMillis = dayObj.optLong("scrollMillis", 0L),
                    reels = dayObj.optInt("reels", 0),
                    posts = dayObj.optInt("posts", 0),
                    tasksDone = dayObj.optInt("tasksDone", 0),
                    hasMonitored = dayObj.has("monitored"),
                    monitored = dayObj.optBoolean("monitored", true)
                )
            }
            result
        } catch (_: Exception) {
            emptyMap()
        }
    }

    private fun saveStats(stats: Map<String, DayStats>, todayKey: String) {
        val pruned = StatsLogic.pruneToRecentDays(stats, todayKey, StatsLogic.RETENTION_DAYS)
        val root = JSONObject()
        for ((dayKey, dayStats) in pruned) {
            val dayObj = JSONObject().apply {
                put("opens", dayStats.opens)
                put("scrollMillis", dayStats.scrollMillis)
                put("reels", dayStats.reels)
                put("posts", dayStats.posts)
                put("tasksDone", dayStats.tasksDone)
                put("monitored", dayStats.monitored)
            }
            root.put(dayKey, dayObj)
        }
        prefs.edit().putString(KEY_STATS_JSON, root.toString()).apply()
    }
}
