package com.devpatel.feedlock.data

import java.util.Calendar
import java.util.Locale
import kotlin.math.ceil

enum class LimitStage {
    NORMAL,
    NUDGE,
    SOFT,
    HARD
}

data class SurfaceLedger(
    val graceUsed: Int = 0,
    val earnedUnlocks: Int = 0,
    val earnedTaskIds: Set<String> = emptySet(),
    val softDismissed: Boolean = false
)

data class DayLedger(
    val dayKey: String,
    val reels: SurfaceLedger = SurfaceLedger(),
    val posts: SurfaceLedger = SurfaceLedger()
) {
    fun forSurface(surface: SurfaceType): SurfaceLedger? = when (surface) {
        SurfaceType.REELS -> reels
        SurfaceType.FEED -> posts
        SurfaceType.UNKNOWN -> null
    }

    fun withSurface(surface: SurfaceType, updated: SurfaceLedger): DayLedger = when (surface) {
        SurfaceType.REELS -> copy(reels = updated)
        SurfaceType.FEED -> copy(posts = updated)
        SurfaceType.UNKNOWN -> this
    }
}

object LimitsLogic {
    const val GRACE_BONUS = 3
    const val EARN_BONUS = 3
    const val MAX_GRACE_PER_DAY = 1
    const val MAX_EARN_UNLOCKS_PER_DAY = 2
    const val MIN_TASK_AGE_FOR_EARN_MS = 10 * 60 * 1000L
    const val LEDGER_RETENTION_DAYS = 7

    fun evaluate(
        count: Int,
        effectiveLimit: Int,
        softDismissed: Boolean = false
    ): LimitStage {
        if (effectiveLimit <= 0) return LimitStage.HARD
        if (count >= effectiveLimit) {
            return if (softDismissed) LimitStage.HARD else LimitStage.SOFT
        }
        if (effectiveLimit >= 3) {
            val nudgeThreshold = ceil(0.7 * effectiveLimit).toInt()
            if (count >= nudgeThreshold) return LimitStage.NUDGE
        }
        return LimitStage.NORMAL
    }

    fun effectiveLimit(baseLimit: Int, ledger: SurfaceLedger): Int =
        baseLimit.coerceAtLeast(0) +
            (ledger.graceUsed.coerceAtLeast(0) * GRACE_BONUS) +
            (ledger.earnedUnlocks.coerceAtLeast(0) * EARN_BONUS)

    fun canUseGrace(settings: SurfaceLimitConfig, ledger: SurfaceLedger): Boolean =
        settings.mode == LimitMode.STAGED &&
            settings.graceEnabled &&
            ledger.graceUsed < MAX_GRACE_PER_DAY

    fun canEarnUnlock(
        settings: SurfaceLimitConfig,
        ledger: SurfaceLedger,
        taskId: String,
        taskCreatedAtMs: Long,
        nowWallClockMs: Long
    ): Pair<Boolean, String?> {
        if (settings.mode != LimitMode.STAGED || !settings.earnEnabled) {
            return false to "Earn unlocks are turned off for this surface."
        }
        if (ledger.earnedUnlocks >= MAX_EARN_UNLOCKS_PER_DAY) {
            return false to "Daily earn unlock limit reached."
        }
        if (taskId.isBlank()) {
            return false to "Invalid task."
        }
        if (taskId in ledger.earnedTaskIds) {
            return false to "This task was already used to earn an unlock today."
        }
        if (taskCreatedAtMs <= 0L || nowWallClockMs - taskCreatedAtMs < MIN_TASK_AGE_FOR_EARN_MS) {
            return false to "Task must be created at least 10 minutes ago."
        }
        return true to null
    }

    /**
     * Uses max(lastSeenDay, today) lexicographically on yyyy-MM-dd so moving the
     * device clock backwards cannot reset daily limits. Moving the clock forward
     * advances the day key and starts a fresh ledger.
     */
    fun resolveDayKey(lastSeenDayKey: String?, todayKey: String): String {
        if (lastSeenDayKey.isNullOrBlank()) return todayKey
        val lastParsed = StatsLogic.parseDayKey(lastSeenDayKey) ?: return todayKey
        val todayParsed = StatsLogic.parseDayKey(todayKey) ?: return lastSeenDayKey
        return if (lastParsed.after(todayParsed)) lastSeenDayKey else todayKey
    }

    fun pruneLedger(
        map: Map<String, DayLedger>,
        activeDayKey: String,
        keepDays: Int = LEDGER_RETENTION_DAYS
    ): Map<String, DayLedger> {
        if (keepDays <= 0) return emptyMap()
        val activeDate = StatsLogic.parseDayKey(activeDayKey) ?: return emptyMap()
        val cal = Calendar.getInstance(Locale.US).apply {
            time = activeDate
            set(Calendar.HOUR_OF_DAY, 12)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            add(Calendar.DAY_OF_YEAR, -(keepDays - 1))
        }
        val cutoffKey = StatsLogic.formatDayKey(cal.time)
        return map.filterKeys { key ->
            StatsLogic.parseDayKey(key) != null && key >= cutoffKey
        }
    }
}
