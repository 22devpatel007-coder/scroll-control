package com.devpatel.feedlock.data

import org.junit.Assert.assertEquals
import org.junit.Test

class LimitsLogicTest {

    @Test
    fun testSettingsClampingAndRoundTrip() {
        val raw = LimitSettings(dailyGoalMinutes = 5)
        val clamped = raw.clamped()
        assertEquals(10, clamped.dailyGoalMinutes)

        val highGoal = LimitSettings(dailyGoalMinutes = 999).clamped()
        assertEquals(600, highGoal.dailyGoalMinutes)

        val restored = LimitSettings.fromMap(clamped.toMap())
        assertEquals(clamped, restored)
    }

    @Test(expected = IllegalArgumentException::class)
    fun testSettingsFromMapRejectsMissingDailyGoal() {
        LimitSettings.fromMap(emptyMap<String, Any>())
    }

    @Test
    fun testClampDailyGoalBounds() {
        assertEquals(10, LimitsLogic.clampDailyGoal(0))
        assertEquals(10, LimitsLogic.clampDailyGoal(10))
        assertEquals(60, LimitsLogic.clampDailyGoal(60))
        assertEquals(600, LimitsLogic.clampDailyGoal(600))
        assertEquals(600, LimitsLogic.clampDailyGoal(1200))
    }
}
