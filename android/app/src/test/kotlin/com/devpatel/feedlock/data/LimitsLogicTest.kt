package com.devpatel.feedlock.data

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class LimitsLogicTest {

    @Test
    fun testSettingsClampingAndRoundTrip() {
        val raw = LimitSettings(
            reels = SurfaceLimitConfig(LimitMode.STAGED, limit = 500, graceEnabled = true, earnEnabled = false),
            posts = SurfaceLimitConfig(LimitMode.OFF, limit = -5, graceEnabled = false, earnEnabled = true),
            dailyGoalMinutes = 5
        )
        val clamped = raw.clamped()
        assertEquals(200, clamped.reels.limit)
        assertEquals(0, clamped.posts.limit)
        assertEquals(10, clamped.dailyGoalMinutes)

        val highGoal = LimitSettings(dailyGoalMinutes = 999).clamped()
        assertEquals(600, highGoal.dailyGoalMinutes)

        val restored = LimitSettings.fromMap(clamped.toMap())
        assertEquals(clamped, restored)
    }

    @Test(expected = IllegalArgumentException::class)
    fun testSettingsFromMapRejectsInvalidMode() {
        val badMap = mapOf(
            "reels" to mapOf(
                "mode" to "STRICT",
                "limit" to 10,
                "graceEnabled" to true,
                "earnEnabled" to true
            ),
            "posts" to mapOf(
                "mode" to "STAGED",
                "limit" to 30,
                "graceEnabled" to true,
                "earnEnabled" to true
            ),
            "dailyGoalMinutes" to 60
        )
        LimitSettings.fromMap(badMap)
    }

    @Test
    fun testEvaluateStagesWithNudgeThreshold() {
        // limit = 10 -> nudge at ceil(7.0) = 7
        assertEquals(LimitStage.NORMAL, LimitsLogic.evaluate(0, 10))
        assertEquals(LimitStage.NORMAL, LimitsLogic.evaluate(6, 10))
        assertEquals(LimitStage.NUDGE, LimitsLogic.evaluate(7, 10))
        assertEquals(LimitStage.NUDGE, LimitsLogic.evaluate(9, 10))
        assertEquals(LimitStage.SOFT, LimitsLogic.evaluate(10, 10, softDismissed = false))
        assertEquals(LimitStage.HARD, LimitsLogic.evaluate(10, 10, softDismissed = true))
        assertEquals(LimitStage.HARD, LimitsLogic.evaluate(15, 10, softDismissed = true))
    }

    @Test
    fun testEvaluateSkipsNudgeWhenLimitBelowThree() {
        // limit = 2 -> nudge skipped
        assertEquals(LimitStage.NORMAL, LimitsLogic.evaluate(0, 2))
        assertEquals(LimitStage.NORMAL, LimitsLogic.evaluate(1, 2))
        assertEquals(LimitStage.SOFT, LimitsLogic.evaluate(2, 2, softDismissed = false))
        assertEquals(LimitStage.HARD, LimitsLogic.evaluate(2, 2, softDismissed = true))
    }

    @Test
    fun testEvaluateZeroLimitIsImmediateHard() {
        assertEquals(LimitStage.HARD, LimitsLogic.evaluate(0, 0, softDismissed = false))
        assertEquals(LimitStage.HARD, LimitsLogic.evaluate(5, 0, softDismissed = false))
    }

    @Test
    fun testEvaluateLimitLoweredMidDay() {
        // User already scrolled 12 reels, then lowered limit to 5 and dismissed soft
        assertEquals(LimitStage.SOFT, LimitsLogic.evaluate(12, 5, softDismissed = false))
        assertEquals(LimitStage.HARD, LimitsLogic.evaluate(12, 5, softDismissed = true))
    }

    @Test
    fun testGraceAllowedOncePerDayAndAddsBonus() {
        val config = SurfaceLimitConfig(mode = LimitMode.STAGED, limit = 10, graceEnabled = true)
        val fresh = SurfaceLedger()
        assertTrue(LimitsLogic.canUseGrace(config, fresh))
        assertEquals(10, LimitsLogic.effectiveLimit(10, fresh))

        val afterGrace = fresh.copy(graceUsed = 1)
        assertFalse(LimitsLogic.canUseGrace(config, afterGrace))
        assertEquals(13, LimitsLogic.effectiveLimit(10, afterGrace))

        val graceDisabled = config.copy(graceEnabled = false)
        assertFalse(LimitsLogic.canUseGrace(graceDisabled, fresh))
    }

    @Test
    fun testEarnUnlockRules() {
        val config = SurfaceLimitConfig(mode = LimitMode.STAGED, limit = 10, earnEnabled = true)
        val now = 1_000_000_000L
        val oldTaskTime = now - LimitsLogic.MIN_TASK_AGE_FOR_EARN_MS
        val youngTaskTime = now - (LimitsLogic.MIN_TASK_AGE_FOR_EARN_MS - 1_000L)

        // Too young
        val (okYoung, reasonYoung) = LimitsLogic.canEarnUnlock(config, SurfaceLedger(), "t1", youngTaskTime, now)
        assertFalse(okYoung)
        assertNotNull(reasonYoung)

        // Eligible
        val (ok1, reason1) = LimitsLogic.canEarnUnlock(config, SurfaceLedger(), "t1", oldTaskTime, now)
        assertTrue(ok1)
        assertNull(reason1)

        // Same task cannot be reused
        val afterOne = SurfaceLedger(earnedUnlocks = 1, earnedTaskIds = setOf("t1"))
        val (okDup, _) = LimitsLogic.canEarnUnlock(config, afterOne, "t1", oldTaskTime, now)
        assertFalse(okDup)
        assertEquals(13, LimitsLogic.effectiveLimit(10, afterOne))

        // Second different task works
        val (ok2, _) = LimitsLogic.canEarnUnlock(config, afterOne, "t2", oldTaskTime, now)
        assertTrue(ok2)

        // Cap of 2 reached
        val afterTwo = SurfaceLedger(earnedUnlocks = 2, earnedTaskIds = setOf("t1", "t2"))
        val (okCap, _) = LimitsLogic.canEarnUnlock(config, afterTwo, "t3", oldTaskTime, now)
        assertFalse(okCap)
        assertEquals(16, LimitsLogic.effectiveLimit(10, afterTwo))
    }

    @Test
    fun testResolveDayKeyPreventsClockRollbackReset() {
        assertEquals("2026-04-12", LimitsLogic.resolveDayKey(null, "2026-04-12"))
        // Clock moved backwards from Apr 12 to Apr 10 -> stays on Apr 12
        assertEquals("2026-04-12", LimitsLogic.resolveDayKey("2026-04-12", "2026-04-10"))
        // Clock moved forward from Apr 10 to Apr 12 -> advances to Apr 12
        assertEquals("2026-04-12", LimitsLogic.resolveDayKey("2026-04-10", "2026-04-12"))
    }

    @Test
    fun testPruneLedgerRetainsSevenDays() {
        val map = mapOf(
            "2026-04-01" to DayLedger("2026-04-01"),
            "2026-04-03" to DayLedger("2026-04-03"),
            "2026-04-04" to DayLedger("2026-04-04"),
            "2026-04-09" to DayLedger("2026-04-09"),
            "2026-04-10" to DayLedger("2026-04-10"),
            "bad-key" to DayLedger("bad-key")
        )
        val pruned = LimitsLogic.pruneLedger(map, "2026-04-10")
        assertFalse(pruned.containsKey("2026-04-01"))
        assertFalse(pruned.containsKey("2026-04-03"))
        assertFalse(pruned.containsKey("bad-key"))
        assertTrue(pruned.containsKey("2026-04-04"))
        assertTrue(pruned.containsKey("2026-04-09"))
        assertTrue(pruned.containsKey("2026-04-10"))
    }
}
