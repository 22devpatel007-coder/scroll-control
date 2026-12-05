package com.devpatel.feedlock.service

import com.devpatel.feedlock.data.DayLedger
import com.devpatel.feedlock.data.LimitMode
import com.devpatel.feedlock.data.LimitSettings
import com.devpatel.feedlock.data.LimitStage
import com.devpatel.feedlock.data.LimitsLogic
import com.devpatel.feedlock.data.SurfaceLedger
import com.devpatel.feedlock.data.SurfaceLimitConfig
import com.devpatel.feedlock.data.SurfaceType

enum class OverlayStage {
    NONE,
    NUDGE,
    SOFT,
    HARD
}

data class EnforcerOutput(
    val stage: OverlayStage,
    val surface: SurfaceType,
    val remainingItems: Int,
    val usedItems: Int,
    val effectiveLimit: Int,
    val shouldNavigateBackOnReelsHardLock: Boolean = false
)

/**
 * Pure Kotlin state machine for staged scroll limits (Reels and Feed).
 * Separated from Android framework types for unit testing.
 */
class LimitEnforcer {

    companion object {
        const val SOFT_DELAY_MS = 5_000L
        const val REELS_BACK_COOLDOWN_MS = 5_000L
    }

    var currentDayKey: String = ""
        private set

    var currentSurface: SurfaceType = SurfaceType.UNKNOWN
        private set

    var inMemoryReelsCount: Int = 0
        private set

    var inMemoryPostsCount: Int = 0
        private set

    private var reelsSoftPendingAtElapsedMs: Long? = null
    private var postsSoftPendingAtElapsedMs: Long? = null

    private var reelsSoftShown: Boolean = false
    private var postsSoftShown: Boolean = false

    private var reelsHardLockActive: Boolean = false
    private var lastReelsBackAtElapsedMs: Long? = null

    fun syncFromStorage(
        todayKey: String,
        persistedReels: Int,
        persistedPosts: Int,
        settings: LimitSettings,
        ledger: DayLedger
    ) {
        currentDayKey = todayKey
        inMemoryReelsCount = persistedReels.coerceAtLeast(0)
        inMemoryPostsCount = persistedPosts.coerceAtLeast(0)
        reelsSoftPendingAtElapsedMs = null
        postsSoftPendingAtElapsedMs = null
        reelsSoftShown = false
        postsSoftShown = false
        reelsHardLockActive = false
    }

    fun onDayRollover(
        newDayKey: String,
        settings: LimitSettings,
        freshLedger: DayLedger
    ) {
        currentDayKey = newDayKey
        inMemoryReelsCount = 0
        inMemoryPostsCount = 0
        reelsSoftPendingAtElapsedMs = null
        postsSoftPendingAtElapsedMs = null
        reelsSoftShown = false
        postsSoftShown = false
        reelsHardLockActive = false
    }

    fun onSurfaceChanged(
        surface: SurfaceType,
        nowElapsedMs: Long,
        isCooldownActive: Boolean,
        settings: LimitSettings,
        ledger: DayLedger
    ): EnforcerOutput {
        currentSurface = surface
        return evaluateCurrent(
            nowElapsedMs = nowElapsedMs,
            isCooldownActive = isCooldownActive,
            settings = settings,
            ledger = ledger,
            isScrollEvent = false
        )
    }

    fun onItemCounted(
        surface: SurfaceType,
        nowElapsedMs: Long,
        isCooldownActive: Boolean,
        settings: LimitSettings,
        ledger: DayLedger
    ): EnforcerOutput {
        currentSurface = surface
        when (surface) {
            SurfaceType.REELS -> inMemoryReelsCount += 1
            SurfaceType.FEED -> inMemoryPostsCount += 1
            SurfaceType.UNKNOWN -> Unit
        }
        return evaluateCurrent(
            nowElapsedMs = nowElapsedMs,
            isCooldownActive = isCooldownActive,
            settings = settings,
            ledger = ledger,
            isScrollEvent = true
        )
    }

    fun onTick(
        nowElapsedMs: Long,
        isCooldownActive: Boolean,
        settings: LimitSettings,
        ledger: DayLedger
    ): EnforcerOutput {
        return evaluateCurrent(
            nowElapsedMs = nowElapsedMs,
            isCooldownActive = isCooldownActive,
            settings = settings,
            ledger = ledger,
            isScrollEvent = false
        )
    }

    private fun evaluateCurrent(
        nowElapsedMs: Long,
        isCooldownActive: Boolean,
        settings: LimitSettings,
        ledger: DayLedger,
        isScrollEvent: Boolean
    ): EnforcerOutput {
        val surface = currentSurface
        if (surface == SurfaceType.UNKNOWN) {
            reelsHardLockActive = false
            return EnforcerOutput(
                stage = OverlayStage.NONE,
                surface = surface,
                remainingItems = 0,
                usedItems = 0,
                effectiveLimit = 0,
                shouldNavigateBackOnReelsHardLock = false
            )
        }

        val config = settings.configFor(surface)
        val surfaceLedger = ledger.forSurface(surface) ?: SurfaceLedger()
        val used = countFor(surface)

        if (config == null || config.mode == LimitMode.OFF) {
            clearSoftPending(surface)
            if (surface == SurfaceType.REELS) {
                reelsHardLockActive = false
            }
            return EnforcerOutput(
                stage = OverlayStage.NONE,
                surface = surface,
                remainingItems = 0,
                usedItems = used,
                effectiveLimit = 0,
                shouldNavigateBackOnReelsHardLock = false
            )
        }

        val effectiveLimit = LimitsLogic.effectiveLimit(config.limit, surfaceLedger)
        val remaining = (effectiveLimit - used).coerceAtLeast(0)

        if (isCooldownActive) {
            if (surface == SurfaceType.REELS) {
                reelsHardLockActive = false
            }
            return EnforcerOutput(
                stage = OverlayStage.NONE,
                surface = surface,
                remainingItems = remaining,
                usedItems = used,
                effectiveLimit = effectiveLimit,
                shouldNavigateBackOnReelsHardLock = false
            )
        }

        val stage = resolveStage(
            surface = surface,
            used = used,
            effectiveLimit = effectiveLimit,
            config = config,
            surfaceLedger = surfaceLedger,
            nowElapsedMs = nowElapsedMs,
            isScrollEvent = isScrollEvent
        )

        val shouldNavigateBack = if (surface == SurfaceType.REELS && stage == OverlayStage.HARD) {
            val enteringHardLock = !reelsHardLockActive
            reelsHardLockActive = true
            if (enteringHardLock && canNavigateBackOnReels(nowElapsedMs)) {
                lastReelsBackAtElapsedMs = nowElapsedMs
                true
            } else {
                false
            }
        } else {
            if (surface == SurfaceType.REELS) {
                reelsHardLockActive = false
            }
            false
        }

        return EnforcerOutput(
            stage = stage,
            surface = surface,
            remainingItems = remaining,
            usedItems = used,
            effectiveLimit = effectiveLimit,
            shouldNavigateBackOnReelsHardLock = shouldNavigateBack
        )
    }

    private fun resolveStage(
        surface: SurfaceType,
        used: Int,
        effectiveLimit: Int,
        config: SurfaceLimitConfig,
        surfaceLedger: SurfaceLedger,
        nowElapsedMs: Long,
        isScrollEvent: Boolean
    ): OverlayStage {
        if (effectiveLimit <= 0) {
            clearSoftPending(surface)
            setSoftShown(surface, false)
            return OverlayStage.HARD
        }

        if (used < effectiveLimit) {
            clearSoftPending(surface)
            setSoftShown(surface, false)
            return when (LimitsLogic.evaluate(used, effectiveLimit, surfaceLedger.softDismissed)) {
                LimitStage.NUDGE -> OverlayStage.NUDGE
                LimitStage.NORMAL -> OverlayStage.NONE
                LimitStage.SOFT -> OverlayStage.SOFT
                LimitStage.HARD -> OverlayStage.HARD
            }
        }

        if (surfaceLedger.softDismissed) {
            clearSoftPending(surface)
            setSoftShown(surface, false)
            return OverlayStage.HARD
        }

        val pendingAt = getSoftPending(surface)
        if (pendingAt != null) {
            val elapsed = nowElapsedMs - pendingAt
            if (isScrollEvent || elapsed >= SOFT_DELAY_MS) {
                clearSoftPending(surface)
                setSoftShown(surface, true)
                return OverlayStage.SOFT
            }
            return OverlayStage.NONE
        }

        if (isSoftShown(surface)) {
            return OverlayStage.SOFT
        }

        // If limit was lowered mid-day below current count, go straight to HARD.
        if (used > effectiveLimit) {
            return OverlayStage.HARD
        }

        // used == effectiveLimit
        if (isScrollEvent) {
            // Count just reached the limit: keep last allowed item visible for 5s.
            setSoftPending(surface, nowElapsedMs)
            return OverlayStage.NONE
        }

        // Surface entered or ticked while already at limit (e.g., after service restart).
        setSoftShown(surface, true)
        return OverlayStage.SOFT
    }

    private fun canNavigateBackOnReels(nowElapsedMs: Long): Boolean {
        val lastBack = lastReelsBackAtElapsedMs ?: return true
        return (nowElapsedMs - lastBack) >= REELS_BACK_COOLDOWN_MS
    }

    private fun countFor(surface: SurfaceType): Int = when (surface) {
        SurfaceType.REELS -> inMemoryReelsCount
        SurfaceType.FEED -> inMemoryPostsCount
        SurfaceType.UNKNOWN -> 0
    }

    private fun getSoftPending(surface: SurfaceType): Long? = when (surface) {
        SurfaceType.REELS -> reelsSoftPendingAtElapsedMs
        SurfaceType.FEED -> postsSoftPendingAtElapsedMs
        SurfaceType.UNKNOWN -> null
    }

    private fun setSoftPending(surface: SurfaceType, elapsedMs: Long) {
        when (surface) {
            SurfaceType.REELS -> reelsSoftPendingAtElapsedMs = elapsedMs
            SurfaceType.FEED -> postsSoftPendingAtElapsedMs = elapsedMs
            SurfaceType.UNKNOWN -> Unit
        }
    }

    private fun clearSoftPending(surface: SurfaceType) {
        when (surface) {
            SurfaceType.REELS -> reelsSoftPendingAtElapsedMs = null
            SurfaceType.FEED -> postsSoftPendingAtElapsedMs = null
            SurfaceType.UNKNOWN -> Unit
        }
    }

    private fun isSoftShown(surface: SurfaceType): Boolean = when (surface) {
        SurfaceType.REELS -> reelsSoftShown
        SurfaceType.FEED -> postsSoftShown
        SurfaceType.UNKNOWN -> false
    }

    private fun setSoftShown(surface: SurfaceType, shown: Boolean) {
        when (surface) {
            SurfaceType.REELS -> reelsSoftShown = shown
            SurfaceType.FEED -> postsSoftShown = shown
            SurfaceType.UNKNOWN -> Unit
        }
    }
}
