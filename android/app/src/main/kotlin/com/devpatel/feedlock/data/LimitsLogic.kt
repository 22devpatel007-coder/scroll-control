package com.devpatel.feedlock.data

object LimitsLogic {
    fun clampDailyGoal(minutes: Int): Int =
        minutes.coerceIn(LimitSettings.MIN_DAILY_GOAL_MINUTES, LimitSettings.MAX_DAILY_GOAL_MINUTES)
}
