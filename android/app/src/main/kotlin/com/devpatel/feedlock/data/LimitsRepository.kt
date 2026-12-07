package com.devpatel.feedlock.data

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONObject

/**
 * Persists daily scroll goal settings in a dedicated SharedPreferences file
 * (`feedlock_limits`), separate from `feedlock_prefs`, `feedlock_todos`,
 * and `feedlock_stats`.
 */
class LimitsRepository(private val prefs: SharedPreferences) {

    constructor(context: Context) : this(
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    )

    companion object {
        const val PREFS_NAME = "feedlock_limits"
        const val KEY_SETTINGS_JSON = "settings_json"
    }

    @Synchronized
    fun getSettings(): LimitSettings {
        val jsonString = prefs.getString(KEY_SETTINGS_JSON, null)
        if (jsonString.isNullOrBlank()) return LimitSettings()
        return try {
            val root = JSONObject(jsonString)
            LimitSettings(
                dailyGoalMinutes = root.optInt(
                    "dailyGoalMinutes",
                    LimitSettings.DEFAULT_DAILY_GOAL_MINUTES
                )
            ).clamped()
        } catch (_: Exception) {
            LimitSettings()
        }
    }

    @Synchronized
    fun saveSettings(settings: LimitSettings) {
        val clamped = settings.clamped()
        val root = JSONObject().apply {
            put("dailyGoalMinutes", clamped.dailyGoalMinutes)
        }
        prefs.edit().putString(KEY_SETTINGS_JSON, root.toString()).apply()
    }
}
