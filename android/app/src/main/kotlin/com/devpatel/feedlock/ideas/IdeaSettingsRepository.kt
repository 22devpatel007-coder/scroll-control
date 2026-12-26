package com.devpatel.feedlock.ideas

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray

data class IdeaSettingsData(
    val captureEnabled: Boolean = false,
    val remindersEnabled: Boolean = false,
    val times: List<Int> = IdeaLogic.DEFAULT_TIMES,
    val lastReminderId: String? = null
)

class IdeaSettingsRepository(private val prefs: SharedPreferences) {

    constructor(context: Context) : this(
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    )

    companion object {
        const val PREFS_NAME = "feedlock_ideas"
        const val KEY_CAPTURE_ENABLED = "capture_enabled"
        const val KEY_REMINDERS_ENABLED = "reminders_enabled"
        const val KEY_TIMES_JSON = "times_json"
        const val KEY_LAST_REMINDER_ID = "last_reminder_id"
    }

    @Synchronized
    fun load(): IdeaSettingsData {
        return try {
            val captureEnabled = prefs.getBoolean(KEY_CAPTURE_ENABLED, false)
            val remindersEnabled = prefs.getBoolean(KEY_REMINDERS_ENABLED, false)
            val rawTimes = prefs.getString(KEY_TIMES_JSON, null)
            val times = if (rawTimes.isNullOrBlank()) {
                IdeaLogic.DEFAULT_TIMES
            } else {
                parseTimesJson(rawTimes)
            }
            val lastReminderId = prefs.getString(KEY_LAST_REMINDER_ID, null)
                ?.takeIf { it.isNotBlank() }
            IdeaSettingsData(
                captureEnabled = captureEnabled,
                remindersEnabled = remindersEnabled,
                times = times,
                lastReminderId = lastReminderId
            )
        } catch (_: Exception) {
            throw IdeaException("STORAGE", "Couldn't read saved idea settings.")
        }
    }

    @Synchronized
    fun saveSettings(
        captureEnabled: Boolean,
        remindersEnabled: Boolean,
        times: List<Int>
    ): IdeaSettingsData {
        val validTimes = IdeaLogic.validateTimes(times)
        val json = JSONArray().apply {
            for (minutes in validTimes) {
                put(minutes)
            }
        }
        return try {
            val lastReminderId = prefs.getString(KEY_LAST_REMINDER_ID, null)
                ?.takeIf { it.isNotBlank() }
            prefs.edit()
                .putBoolean(KEY_CAPTURE_ENABLED, captureEnabled)
                .putBoolean(KEY_REMINDERS_ENABLED, remindersEnabled)
                .putString(KEY_TIMES_JSON, json.toString())
                .apply()
            IdeaSettingsData(
                captureEnabled = captureEnabled,
                remindersEnabled = remindersEnabled,
                times = validTimes,
                lastReminderId = lastReminderId
            )
        } catch (_: Exception) {
            throw IdeaException("STORAGE", "Couldn't save idea settings.")
        }
    }

    @Synchronized
    fun getLastReminderId(): String? {
        return try {
            prefs.getString(KEY_LAST_REMINDER_ID, null)?.takeIf { it.isNotBlank() }
        } catch (_: Exception) {
            throw IdeaException("STORAGE", "Couldn't read saved idea settings.")
        }
    }

    @Synchronized
    fun setLastReminderId(id: String?) {
        try {
            val editor = prefs.edit()
            if (id.isNullOrBlank()) {
                editor.remove(KEY_LAST_REMINDER_ID)
            } else {
                editor.putString(KEY_LAST_REMINDER_ID, id)
            }
            editor.apply()
        } catch (_: Exception) {
            throw IdeaException("STORAGE", "Couldn't save idea settings.")
        }
    }

    private fun parseTimesJson(rawJson: String): List<Int> {
        val array = JSONArray(rawJson)
        val parsed = ArrayList<Int>(array.length())
        for (i in 0 until array.length()) {
            val item = array.get(i)
            if (item !is Int) {
                throw IdeaException("STORAGE", "Couldn't read saved idea settings.")
            }
            parsed.add(item)
        }
        return IdeaLogic.validateTimes(parsed)
    }
}
