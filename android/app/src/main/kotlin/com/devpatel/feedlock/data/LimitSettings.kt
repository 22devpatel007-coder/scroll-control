package com.devpatel.feedlock.data

data class LimitSettings(
    val dailyGoalMinutes: Int = DEFAULT_DAILY_GOAL_MINUTES
) {
    fun clamped(): LimitSettings = copy(
        dailyGoalMinutes = LimitsLogic.clampDailyGoal(dailyGoalMinutes)
    )

    fun toMap(): Map<String, Any> = mapOf(
        "dailyGoalMinutes" to dailyGoalMinutes
    )

    companion object {
        const val MIN_DAILY_GOAL_MINUTES = 10
        const val MAX_DAILY_GOAL_MINUTES = 600
        const val DEFAULT_DAILY_GOAL_MINUTES = 60

        fun fromMap(map: Map<*, *>): LimitSettings {
            val rawGoal = map["dailyGoalMinutes"] as? Number
                ?: throw IllegalArgumentException("dailyGoalMinutes must be a number")

            return LimitSettings(
                dailyGoalMinutes = LimitsLogic.clampDailyGoal(rawGoal.toInt())
            )
        }
    }
}
