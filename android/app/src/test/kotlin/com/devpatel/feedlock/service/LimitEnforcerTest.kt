package com.devpatel.feedlock.service

import com.devpatel.feedlock.data.DayLedger
import com.devpatel.feedlock.data.LimitMode
import com.devpatel.feedlock.data.LimitSettings
import com.devpatel.feedlock.data.SurfaceLedger
import com.devpatel.feedlock.data.SurfaceLimitConfig
import com.devpatel.feedlock.data.SurfaceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class LimitEnforcerTest {

    private val day1 = "2026-12-05"
    private val day2 = "2026-12-06"

    private fun settings(
        reelsLimit: Int = 10,
        postsLimit: Int = 30,
        reelsMode: LimitMode = LimitMode.STAGED,
        postsMode: LimitMode = LimitMode.STAGED
    ) = LimitSettings(
        reels = SurfaceLimitConfig(mode = reelsMode, limit = reelsLimit),
        posts = SurfaceLimitConfig(mode = postsMode, limit = postsLimit)
    )

    @Test
    fun normalToNudgeToSoftAfterFiveSecondsToHard() {
        val enforcer = LimitEnforcer()
        val cfg = settings(reelsLimit = 10)
        val ledger = DayLedger(day1)
        enforcer.syncFromStorage(day1, 0, 0, cfg, ledger)

        // 1..6 -> NONE (ceil(0.7 * 10) = 7)
        var out = enforcer.onSurfaceChanged(SurfaceType.REELS, 1_000L, false, cfg, ledger)
        assertEquals(OverlayStage.NONE, out.stage)
        for (i in 1..6) {
            out = enforcer.onItemCounted(SurfaceType.REELS, 1_000L + i * 1_000L, false, cfg, ledger)
            assertEquals(OverlayStage.NONE, out.stage)
            assertEquals(10 - i, out.remainingItems)
        }

        // 7..9 -> NUDGE
        for (i in 7..9) {
            out = enforcer.onItemCounted(SurfaceType.REELS, 1_000L + i * 1_000L, false, cfg, ledger)
            assertEquals(OverlayStage.NUDGE, out.stage)
            assertEquals(10 - i, out.remainingItems)
        }

        // 10 -> reaches limit, stays NONE for 5s so last allowed item stays visible
        out = enforcer.onItemCounted(SurfaceType.REELS, 11_000L, false, cfg, ledger)
        assertEquals(OverlayStage.NONE, out.stage)
        assertEquals(0, out.remainingItems)

        // Tick before 5s -> still NONE
        out = enforcer.onTick(15_999L, false, cfg, ledger)
        assertEquals(OverlayStage.NONE, out.stage)

        // Tick at 5s -> SOFT
        out = enforcer.onTick(16_000L, false, cfg, ledger)
        assertEquals(OverlayStage.SOFT, out.stage)

        // Soft dismissed -> HARD (and Reels back action fires once)
        val hardLedger = DayLedger(day1, reels = SurfaceLedger(softDismissed = true))
        out = enforcer.onTick(16_500L, false, cfg, hardLedger)
        assertEquals(OverlayStage.HARD, out.stage)
        assertTrue(out.shouldNavigateBackOnReelsHardLock)
    }

    @Test
    fun softAppearsImmediatelyWhenUserScrollsWhilePending() {
        val enforcer = LimitEnforcer()
        val cfg = settings(postsLimit = 5)
        val ledger = DayLedger(day1)
        enforcer.syncFromStorage(day1, 0, 4, cfg, ledger)

        // 5th post -> pending 5s
        var out = enforcer.onItemCounted(SurfaceType.FEED, 10_000L, false, cfg, ledger)
        assertEquals(OverlayStage.NONE, out.stage)

        // User scrolls again 1s later -> SOFT immediately
        out = enforcer.onItemCounted(SurfaceType.FEED, 11_000L, false, cfg, ledger)
        assertEquals(OverlayStage.SOFT, out.stage)

        // Subsequent tick keeps SOFT (does not jump to HARD)
        out = enforcer.onTick(11_500L, false, cfg, ledger)
        assertEquals(OverlayStage.SOFT, out.stage)
    }

    @Test
    fun limitZeroIsImmediateHardLock() {
        val enforcer = LimitEnforcer()
        val cfg = settings(reelsLimit = 0)
        val ledger = DayLedger(day1)
        enforcer.syncFromStorage(day1, 0, 0, cfg, ledger)

        val out = enforcer.onSurfaceChanged(SurfaceType.REELS, 1_000L, false, cfg, ledger)
        assertEquals(OverlayStage.HARD, out.stage)
        assertEquals(0, out.effectiveLimit)
        assertEquals(0, out.remainingItems)
        assertTrue(out.shouldNavigateBackOnReelsHardLock)
    }

    @Test
    fun graceAndEarnReopenLockedSurface() {
        val enforcer = LimitEnforcer()
        val cfg = settings(reelsLimit = 10)
        val initialLedger = DayLedger(day1, reels = SurfaceLedger(softDismissed = true))
        enforcer.syncFromStorage(day1, 10, 0, cfg, initialLedger)

        var out = enforcer.onSurfaceChanged(SurfaceType.REELS, 1_000L, false, cfg, initialLedger)
        assertEquals(OverlayStage.HARD, out.stage)

        // Grace adds +3 (effectiveLimit = 13); count = 10 -> ceil(0.7 * 13) = 10 -> NUDGE
        val graceLedger = DayLedger(day1, reels = SurfaceLedger(graceUsed = 1, softDismissed = false))
        out = enforcer.onTick(2_000L, false, cfg, graceLedger)
        assertEquals(OverlayStage.NUDGE, out.stage)
        assertEquals(13, out.effectiveLimit)
        assertEquals(3, out.remainingItems)

        // Earn adds another +3 (effectiveLimit = 16); count = 10 -> NORMAL (NONE), ceil(0.7 * 16) = 12
        val earnLedger = DayLedger(
            day1,
            reels = SurfaceLedger(graceUsed = 1, earnedUnlocks = 1, earnedTaskIds = setOf("t1"))
        )
        out = enforcer.onTick(3_000L, false, cfg, earnLedger)
        assertEquals(OverlayStage.NONE, out.stage)
        assertEquals(16, out.effectiveLimit)
        assertEquals(6, out.remainingItems)
    }

    @Test
    fun cooldownHidesOverlayAndReevaluatesAfterwards() {
        val enforcer = LimitEnforcer()
        val cfg = settings(reelsLimit = 10)
        val ledger = DayLedger(day1, reels = SurfaceLedger(softDismissed = true))
        enforcer.syncFromStorage(day1, 10, 0, cfg, ledger)

        // Cooldown active -> NONE, no back action
        var out = enforcer.onSurfaceChanged(SurfaceType.REELS, 1_000L, true, cfg, ledger)
        assertEquals(OverlayStage.NONE, out.stage)
        assertFalse(out.shouldNavigateBackOnReelsHardLock)

        // Cooldown ends -> HARD
        out = enforcer.onTick(10_000L, false, cfg, ledger)
        assertEquals(OverlayStage.HARD, out.stage)
        assertTrue(out.shouldNavigateBackOnReelsHardLock)
    }

    @Test
    fun midnightRolloverReleasesLock() {
        val enforcer = LimitEnforcer()
        val cfg = settings(reelsLimit = 10)
        val day1Ledger = DayLedger(day1, reels = SurfaceLedger(softDismissed = true))
        enforcer.syncFromStorage(day1, 10, 5, cfg, day1Ledger)

        var out = enforcer.onSurfaceChanged(SurfaceType.REELS, 1_000L, false, cfg, day1Ledger)
        assertEquals(OverlayStage.HARD, out.stage)

        val day2Ledger = DayLedger(day2)
        enforcer.onDayRollover(day2, cfg, day2Ledger)
        assertEquals(0, enforcer.inMemoryReelsCount)
        assertEquals(0, enforcer.inMemoryPostsCount)

        out = enforcer.onTick(2_000L, false, cfg, day2Ledger)
        assertEquals(OverlayStage.NONE, out.stage)
        assertEquals(10, out.remainingItems)
    }

    @Test
    fun limitLoweredMidDayBelowCurrentCountGoesToHard() {
        val enforcer = LimitEnforcer()
        val highCfg = settings(reelsLimit = 10)
        val ledger = DayLedger(day1)
        enforcer.syncFromStorage(day1, 8, 0, highCfg, ledger)

        var out = enforcer.onSurfaceChanged(SurfaceType.REELS, 1_000L, false, highCfg, ledger)
        assertEquals(OverlayStage.NUDGE, out.stage)

        val loweredCfg = settings(reelsLimit = 5)
        out = enforcer.onTick(2_000L, false, loweredCfg, ledger)
        assertEquals(OverlayStage.HARD, out.stage)
    }

    @Test
    fun unknownSurfaceAndOffModeReturnNone() {
        val enforcer = LimitEnforcer()
        val cfg = settings(reelsLimit = 0, postsMode = LimitMode.OFF)
        val ledger = DayLedger(day1)
        enforcer.syncFromStorage(day1, 0, 50, cfg, ledger)

        val unknownOut = enforcer.onSurfaceChanged(SurfaceType.UNKNOWN, 1_000L, false, cfg, ledger)
        assertEquals(OverlayStage.NONE, unknownOut.stage)
        assertFalse(unknownOut.shouldNavigateBackOnReelsHardLock)

        val offOut = enforcer.onSurfaceChanged(SurfaceType.FEED, 2_000L, false, cfg, ledger)
        assertEquals(OverlayStage.NONE, offOut.stage)
    }

    @Test
    fun reelsBackActionFiresOncePerLockEntryAndRespectsFiveSecondGuard() {
        val enforcer = LimitEnforcer()
        val cfg = settings(reelsLimit = 0)
        val ledger = DayLedger(day1)
        enforcer.syncFromStorage(day1, 0, 0, cfg, ledger)

        // First entry into HARD on REELS at t=1_000 -> fires Back
        var out = enforcer.onSurfaceChanged(SurfaceType.REELS, 1_000L, false, cfg, ledger)
        assertEquals(OverlayStage.HARD, out.stage)
        assertTrue(out.shouldNavigateBackOnReelsHardLock)

        // Subsequent tick while still in HARD -> does NOT fire Back again
        out = enforcer.onTick(2_000L, false, cfg, ledger)
        assertEquals(OverlayStage.HARD, out.stage)
        assertFalse(out.shouldNavigateBackOnReelsHardLock)

        // User exited to Search (UNKNOWN), then reopened a reel 2s later (t=3_000) -> blocked by 5s guard
        enforcer.onSurfaceChanged(SurfaceType.UNKNOWN, 2_500L, false, cfg, ledger)
        out = enforcer.onSurfaceChanged(SurfaceType.REELS, 3_000L, false, cfg, ledger)
        assertEquals(OverlayStage.HARD, out.stage)
        assertFalse(out.shouldNavigateBackOnReelsHardLock)

        // Exited again and reopened at t=6_000 (>= 5s after t=1_000) -> fires Back again
        enforcer.onSurfaceChanged(SurfaceType.UNKNOWN, 5_500L, false, cfg, ledger)
        out = enforcer.onSurfaceChanged(SurfaceType.REELS, 6_000L, false, cfg, ledger)
        assertEquals(OverlayStage.HARD, out.stage)
        assertTrue(out.shouldNavigateBackOnReelsHardLock)
    }
}
