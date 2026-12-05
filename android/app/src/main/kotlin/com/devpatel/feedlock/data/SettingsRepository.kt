package com.devpatel.feedlock.data

import android.content.Context
import android.content.SharedPreferences

/**
 * Stores user-configurable feature toggles locally in `feedlock_stats`.
 */
class SettingsRepository(context: Context) {

    private val prefs: SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    @Synchronized
    fun isPauseEnabled(): Boolean =
        prefs.getBoolean(KEY_PAUSE_ENABLED, DEFAULT_PAUSE_ENABLED)

    @Synchronized
    fun setPauseEnabled(enabled: Boolean) {
        prefs.edit().putBoolean(KEY_PAUSE_ENABLED, enabled).apply()
    }

    companion object {
        private const val PREFS_NAME = "feedlock_stats"
        private const val KEY_PAUSE_ENABLED = "pause_enabled"
        private const val DEFAULT_PAUSE_ENABLED = true
    }
}
