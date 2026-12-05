package com.devpatel.feedlock.data

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import org.json.JSONObject

/**
 * Persists scroll limit settings and per-day unlock ledgers in a dedicated
 * SharedPreferences file (`feedlock_limits`), separate from `feedlock_prefs`,
 * `feedlock_todos`, and `feedlock_stats`.
 */
class LimitsRepository(private val prefs: SharedPreferences) {

    constructor(context: Context) : this(
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    )

    companion object {
        const val PREFS_NAME = "feedlock_limits"
        const val KEY_SETTINGS_JSON = "settings_json"
        const val KEY_LEDGER_JSON = "ledger_json"
        const val KEY_LAST_SEEN_DAY = "last_seen_day"
    }

    @Synchronized
    fun getSettings(): LimitSettings {
        val jsonString = prefs.getString(KEY_SETTINGS_JSON, null)
        if (jsonString.isNullOrBlank()) return LimitSettings()
        return try {
            val root = JSONObject(jsonString)
            val reelsObj = root.optJSONObject("reels")
            val postsObj = root.optJSONObject("posts")
            if (reelsObj == null || postsObj == null) {
                LimitSettings()
            } else {
                LimitSettings(
                    reels = parseSurfaceConfig(reelsObj, SurfaceLimitConfig.DEFAULT_REELS_LIMIT),
                    posts = parseSurfaceConfig(postsObj, SurfaceLimitConfig.DEFAULT_POSTS_LIMIT),
                    dailyGoalMinutes = root.optInt(
                        "dailyGoalMinutes",
                        LimitSettings.DEFAULT_DAILY_GOAL_MINUTES
                    )
                ).clamped()
            }
        } catch (_: Exception) {
            LimitSettings()
        }
    }

    @Synchronized
    fun saveSettings(settings: LimitSettings) {
        val clamped = settings.clamped()
        val root = JSONObject().apply {
            put("reels", surfaceConfigToJson(clamped.reels))
            put("posts", surfaceConfigToJson(clamped.posts))
            put("dailyGoalMinutes", clamped.dailyGoalMinutes)
        }
        prefs.edit().putString(KEY_SETTINGS_JSON, root.toString()).apply()
    }

    @Synchronized
    fun getTodayLedger(): DayLedger {
        val activeDayKey = resolveAndPersistActiveDayKey()
        val ledgers = loadLedgers()
        return ledgers[activeDayKey] ?: DayLedger(dayKey = activeDayKey)
    }

    @Synchronized
    fun markSoftDismissed(surface: SurfaceType) {
        if (surface == SurfaceType.UNKNOWN) return
        val activeDayKey = resolveAndPersistActiveDayKey()
        val ledgers = loadLedgers().toMutableMap()
        val currentDay = ledgers[activeDayKey] ?: DayLedger(dayKey = activeDayKey)
        val currentSurface = currentDay.forSurface(surface) ?: return
        if (currentSurface.softDismissed) return

        ledgers[activeDayKey] = currentDay.withSurface(
            surface,
            currentSurface.copy(softDismissed = true)
        )
        saveLedgers(ledgers, activeDayKey)
    }

    @Synchronized
    fun useGrace(surface: SurfaceType): Boolean {
        if (surface == SurfaceType.UNKNOWN) return false
        val settings = getSettings()
        val surfaceSettings = settings.configFor(surface) ?: return false
        val activeDayKey = resolveAndPersistActiveDayKey()
        val ledgers = loadLedgers().toMutableMap()
        val currentDay = ledgers[activeDayKey] ?: DayLedger(dayKey = activeDayKey)
        val currentSurface = currentDay.forSurface(surface) ?: return false

        if (!LimitsLogic.canUseGrace(surfaceSettings, currentSurface)) {
            return false
        }

        ledgers[activeDayKey] = currentDay.withSurface(
            surface,
            currentSurface.copy(graceUsed = currentSurface.graceUsed + 1)
        )
        saveLedgers(ledgers, activeDayKey)
        return true
    }

    @Synchronized
    fun tryEarnUnlock(
        surface: SurfaceType,
        taskId: String,
        taskCreatedAtMs: Long,
        nowMs: Long = System.currentTimeMillis()
    ): Pair<Boolean, String?> {
        if (surface == SurfaceType.UNKNOWN) return false to "Unknown surface."
        val settings = getSettings()
        val surfaceSettings = settings.configFor(surface) ?: return false to "Unknown surface."
        val activeDayKey = resolveAndPersistActiveDayKey()
        val ledgers = loadLedgers().toMutableMap()
        val currentDay = ledgers[activeDayKey] ?: DayLedger(dayKey = activeDayKey)
        val currentSurface = currentDay.forSurface(surface) ?: return false to "Unknown surface."

        val (eligible, reason) = LimitsLogic.canEarnUnlock(
            settings = surfaceSettings,
            ledger = currentSurface,
            taskId = taskId,
            taskCreatedAtMs = taskCreatedAtMs,
            nowWallClockMs = nowMs
        )
        if (!eligible) return false to reason

        ledgers[activeDayKey] = currentDay.withSurface(
            surface,
            currentSurface.copy(
                earnedUnlocks = currentSurface.earnedUnlocks + 1,
                earnedTaskIds = currentSurface.earnedTaskIds + taskId
            )
        )
        saveLedgers(ledgers, activeDayKey)
        return true to null
    }

    private fun resolveAndPersistActiveDayKey(): String {
        val todayKey = StatsLogic.todayKey()
        val lastSeen = prefs.getString(KEY_LAST_SEEN_DAY, null)
        val activeDayKey = LimitsLogic.resolveDayKey(lastSeen, todayKey)
        if (activeDayKey != lastSeen) {
            prefs.edit().putString(KEY_LAST_SEEN_DAY, activeDayKey).apply()
        }
        return activeDayKey
    }

    private fun loadLedgers(): Map<String, DayLedger> {
        val jsonString = prefs.getString(KEY_LEDGER_JSON, null)
        if (jsonString.isNullOrBlank()) return emptyMap()
        return try {
            val root = JSONObject(jsonString)
            val result = mutableMapOf<String, DayLedger>()
            val keys = root.keys()
            while (keys.hasNext()) {
                val dayKey = keys.next()
                if (StatsLogic.parseDayKey(dayKey) == null) continue
                val dayObj = root.optJSONObject(dayKey) ?: continue
                result[dayKey] = DayLedger(
                    dayKey = dayKey,
                    reels = parseSurfaceLedger(dayObj.optJSONObject("reels")),
                    posts = parseSurfaceLedger(dayObj.optJSONObject("posts"))
                )
            }
            result
        } catch (_: Exception) {
            emptyMap()
        }
    }

    private fun saveLedgers(ledgers: Map<String, DayLedger>, activeDayKey: String) {
        val pruned = LimitsLogic.pruneLedger(ledgers, activeDayKey, LimitsLogic.LEDGER_RETENTION_DAYS)
        val root = JSONObject()
        for ((dayKey, dayLedger) in pruned) {
            val dayObj = JSONObject().apply {
                put("reels", surfaceLedgerToJson(dayLedger.reels))
                put("posts", surfaceLedgerToJson(dayLedger.posts))
            }
            root.put(dayKey, dayObj)
        }
        prefs.edit().putString(KEY_LEDGER_JSON, root.toString()).apply()
    }

    private fun parseSurfaceConfig(obj: JSONObject, defaultLimit: Int): SurfaceLimitConfig {
        val modeName = obj.optString("mode", LimitMode.STAGED.name)
        val mode = try {
            LimitMode.valueOf(modeName)
        } catch (_: IllegalArgumentException) {
            LimitMode.STAGED
        }
        return SurfaceLimitConfig(
            mode = mode,
            limit = obj.optInt("limit", defaultLimit),
            graceEnabled = obj.optBoolean("graceEnabled", true),
            earnEnabled = obj.optBoolean("earnEnabled", true)
        ).clamped()
    }

    private fun surfaceConfigToJson(config: SurfaceLimitConfig): JSONObject = JSONObject().apply {
        put("mode", config.mode.name)
        put("limit", config.limit)
        put("graceEnabled", config.graceEnabled)
        put("earnEnabled", config.earnEnabled)
    }

    private fun parseSurfaceLedger(obj: JSONObject?): SurfaceLedger {
        if (obj == null) return SurfaceLedger()
        val taskIds = mutableSetOf<String>()
        val idsArray = obj.optJSONArray("earnedTaskIds")
        if (idsArray != null) {
            for (i in 0 until idsArray.length()) {
                val id = idsArray.optString(i, "")
                if (id.isNotBlank()) taskIds.add(id)
            }
        }
        return SurfaceLedger(
            graceUsed = obj.optInt("graceUsed", 0).coerceIn(0, LimitsLogic.MAX_GRACE_PER_DAY),
            earnedUnlocks = obj.optInt("earnedUnlocks", 0)
                .coerceIn(0, LimitsLogic.MAX_EARN_UNLOCKS_PER_DAY),
            earnedTaskIds = taskIds,
            softDismissed = obj.optBoolean("softDismissed", false)
        )
    }

    private fun surfaceLedgerToJson(ledger: SurfaceLedger): JSONObject = JSONObject().apply {
        put("graceUsed", ledger.graceUsed)
        put("earnedUnlocks", ledger.earnedUnlocks)
        put("earnedTaskIds", JSONArray(ledger.earnedTaskIds.toList()))
        put("softDismissed", ledger.softDismissed)
    }
}
