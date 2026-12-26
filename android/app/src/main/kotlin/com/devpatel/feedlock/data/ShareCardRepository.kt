package com.devpatel.feedlock.data

import android.content.Context

class ShareCardRepository(private val context: Context) {

    companion object {
        const val KEY_BEST_LEVEL = "best_level"
        const val KEY_SHARE_BASELINE = "share_baseline"
    }

    @Synchronized
    fun getShareCard(period: SharePeriod = SharePeriod.WEEKLY): ShareCardData {
        val appContext = context.applicationContext
        val statsPrefs = appContext.getSharedPreferences(StatsRepository.PREFS_NAME, Context.MODE_PRIVATE)
        val recordedDays = StatsRepository(appContext).getRecorded()
        val settings = LimitsRepository(appContext).getSettings()
        val projectData = try {
            ProjectRepository(appContext).load()
        } catch (_: Exception) {
            ProjectData()
        }

        val todayKey = StatsLogic.todayKey()
        val storedBestLevel = statsPrefs.getInt(KEY_BEST_LEVEL, 1).coerceAtLeast(1)
        val storedBaseline = if (statsPrefs.contains(KEY_SHARE_BASELINE)) {
            statsPrefs.getInt(KEY_SHARE_BASELINE, 0)
        } else {
            null
        }
        val effectiveBaseline = storedBaseline
            ?: ShareCardLogic.computeInitialBaseline(recordedDays, todayKey)?.also { computed ->
                statsPrefs.edit().putInt(KEY_SHARE_BASELINE, computed).apply()
            }

        val data = ShareCardLogic.compute(
            recordedDays = recordedDays,
            settings = settings,
            projectData = projectData,
            bestLevel = storedBestLevel,
            todayKey = todayKey,
            period = period,
            storedBaseline = effectiveBaseline
        )

        if (data.level > storedBestLevel) {
            statsPrefs.edit().putInt(KEY_BEST_LEVEL, data.level).apply()
        }

        return data
    }
}
