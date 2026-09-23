package com.devpatel.feedlock.data

import android.content.Context
import android.content.SharedPreferences
import android.os.SystemClock
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Single source of truth for all persisted native-side state.
 * No remote storage. No PII. Local only, per PRD privacy requirements.
 */
class PrefsRepository(context: Context) {

    private val prefs: SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    // ---------- Today's usage ----------

    fun getTodayUsageMillis(): Long {
        resetIfNewDay()
        return prefs.getLong(KEY_TODAY_USAGE_MS, 0L)
    }

    fun addTodayUsageMillis(deltaMs: Long) {
        resetIfNewDay()
        val current = prefs.getLong(KEY_TODAY_USAGE_MS, 0L)
        prefs.edit().putLong(KEY_TODAY_USAGE_MS, current + deltaMs).apply()
    }

    private fun resetIfNewDay() {
        val today = todayDateString()
        val lastReset = prefs.getString(KEY_LAST_RESET_DATE, null)
        if (lastReset != today) {
            prefs.edit()
                .putLong(KEY_TODAY_USAGE_MS, 0L)
                .putString(KEY_LAST_RESET_DATE, today)
                .apply()
        }
    }

    private fun todayDateString(): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    // ---------- Current session ----------

    fun getSessionStartElapsed(): Long =
        prefs.getLong(KEY_SESSION_START_ELAPSED, NO_SESSION)

    fun setSessionStartElapsed(elapsedRealtimeMs: Long) {
        prefs.edit().putLong(KEY_SESSION_START_ELAPSED, elapsedRealtimeMs).apply()
    }

    fun clearSession() {
        prefs.edit().putLong(KEY_SESSION_START_ELAPSED, NO_SESSION).apply()
    }

    fun getSessionPausedAtElapsed(): Long =
    prefs.getLong(KEY_SESSION_PAUSED_AT_ELAPSED, NO_SESSION)

fun setSessionPausedAtElapsed(elapsedRealtimeMs: Long) {
    prefs.edit().putLong(KEY_SESSION_PAUSED_AT_ELAPSED, elapsedRealtimeMs).apply()
}

fun clearSessionPause() {
    prefs.edit().putLong(KEY_SESSION_PAUSED_AT_ELAPSED, NO_SESSION).apply()
}

    fun isSessionActive(): Boolean = getSessionStartElapsed() != NO_SESSION

    /** Duration of the most recently completed session (the one that just
     * triggered a cooldown), for display on the block screen. */
    fun setLastSessionDurationMillis(durationMs: Long) {
        prefs.edit().putLong(KEY_LAST_SESSION_DURATION_MS, durationMs).apply()
    }

    fun getLastSessionDurationMillis(): Long =
        prefs.getLong(KEY_LAST_SESSION_DURATION_MS, 0L)

    // ---------- Cooldown ----------

    /**
     * @param elapsedRealtimeMs cooldown end per SystemClock.elapsedRealtime() — authoritative
     *   during normal operation (immune to date/time tampering).
     * @param remainingMsSnapshot remaining cooldown at write time — used as the reboot-fallback
     *   recompute basis (elapsedRealtime resets on reboot).
     */
    fun setCooldown(elapsedRealtimeMs: Long, remainingMsSnapshot: Long) {
        prefs.edit()
            .putLong(KEY_COOLDOWN_END_ELAPSED, elapsedRealtimeMs)
            .putLong(KEY_COOLDOWN_REMAINING_SNAPSHOT, remainingMsSnapshot)
            .putLong(KEY_COOLDOWN_SNAPSHOT_WALLCLOCK, System.currentTimeMillis())
            .apply()
        updateBootMarker()
    }

    fun getCooldownEndElapsed(): Long =
        prefs.getLong(KEY_COOLDOWN_END_ELAPSED, NO_COOLDOWN)

    fun getCooldownRemainingSnapshot(): Long =
        prefs.getLong(KEY_COOLDOWN_REMAINING_SNAPSHOT, 0L)

    fun getCooldownSnapshotWallClock(): Long =
        prefs.getLong(KEY_COOLDOWN_SNAPSHOT_WALLCLOCK, 0L)

    /**
     * Authoritative cooldown check — self-heals across reboot.
     *
     * Normal path: elapsedRealtime-based, immune to date/time tampering.
     * Post-reboot path: elapsedRealtime() resets to 0 on boot, so a stored
     * boot marker smaller than the current value proves a reboot happened.
     * In that case, remaining cooldown is recomputed from the wall-clock
     * snapshot taken when the cooldown was last set, then re-anchored to
     * the new elapsedRealtime clock.
     *
     * Accepted gap (documented, not solved in MVP): a user changing the
     * system date specifically during the reboot window — before this
     * method runs again — could shorten the recomputed remainder. Narrow
     * edge case, out of scope for MVP.
     */
    fun isCooldownActive(): Boolean {
        val end = getCooldownEndElapsed()
        if (end == NO_COOLDOWN) return false

        if (didRebootSinceLastMarker()) {
            val remaining = recomputeRemainingAfterReboot()
            if (remaining <= 0L) {
                clearCooldown()
                return false
            }
            setCooldown(SystemClock.elapsedRealtime() + remaining, remaining)
            return true
        }

        updateBootMarker()
        return SystemClock.elapsedRealtime() < end
    }

    fun clearCooldown() {
        prefs.edit()
            .putLong(KEY_COOLDOWN_END_ELAPSED, NO_COOLDOWN)
            .putLong(KEY_COOLDOWN_REMAINING_SNAPSHOT, 0L)
            .putLong(KEY_COOLDOWN_SNAPSHOT_WALLCLOCK, 0L)
            .apply()
        updateBootMarker()
    }

    // ---------- Reboot detection ----------

    private fun didRebootSinceLastMarker(): Boolean {
        val lastMarker = prefs.getLong(KEY_BOOT_MARKER_ELAPSED, 0L)
        return SystemClock.elapsedRealtime() < lastMarker
    }

    private fun updateBootMarker() {
        prefs.edit().putLong(KEY_BOOT_MARKER_ELAPSED, SystemClock.elapsedRealtime()).apply()
    }

    private fun recomputeRemainingAfterReboot(): Long {
        val snapshotRemaining = getCooldownRemainingSnapshot()
        val snapshotWallClock = getCooldownSnapshotWallClock()
        if (snapshotWallClock == 0L) return 0L
        val elapsedSinceSnapshot = System.currentTimeMillis() - snapshotWallClock
        return snapshotRemaining - elapsedSinceSnapshot
    }

    companion object {
        private const val PREFS_NAME = "feedlock_prefs"

        private const val KEY_TODAY_USAGE_MS = "today_usage_ms"
        private const val KEY_LAST_RESET_DATE = "last_reset_date"
        private const val KEY_SESSION_START_ELAPSED = "session_start_elapsed"
        private const val KEY_LAST_SESSION_DURATION_MS = "last_session_duration_ms"
        private const val KEY_COOLDOWN_END_ELAPSED = "cooldown_end_elapsed"
        private const val KEY_COOLDOWN_REMAINING_SNAPSHOT = "cooldown_remaining_snapshot"
        private const val KEY_COOLDOWN_SNAPSHOT_WALLCLOCK = "cooldown_snapshot_wallclock"
        private const val KEY_BOOT_MARKER_ELAPSED = "boot_marker_elapsed"
        private const val KEY_SESSION_PAUSED_AT_ELAPSED = "session_paused_at_elapsed"

        const val NO_SESSION = -1L
        const val NO_COOLDOWN = -1L
    }
}