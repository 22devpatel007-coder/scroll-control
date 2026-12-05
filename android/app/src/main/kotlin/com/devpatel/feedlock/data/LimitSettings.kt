package com.devpatel.feedlock.data

enum class SurfaceType {
    REELS,
    FEED,
    UNKNOWN
}

enum class LimitMode {
    OFF,
    STAGED
}

data class SurfaceLimitConfig(
    val mode: LimitMode = LimitMode.STAGED,
    val limit: Int = DEFAULT_REELS_LIMIT,
    val graceEnabled: Boolean = true,
    val earnEnabled: Boolean = true
) {
    fun clamped(): SurfaceLimitConfig = copy(
        limit = limit.coerceIn(MIN_LIMIT, MAX_LIMIT)
    )

    fun toMap(): Map<String, Any> = mapOf(
        "mode" to mode.name,
        "limit" to limit,
        "graceEnabled" to graceEnabled,
        "earnEnabled" to earnEnabled
    )

    companion object {
        const val MIN_LIMIT = 0
        const val MAX_LIMIT = 200
        const val DEFAULT_REELS_LIMIT = 10
        const val DEFAULT_POSTS_LIMIT = 30

        fun fromMap(map: Map<*, *>): SurfaceLimitConfig {
            val rawMode = map["mode"] as? String
                ?: throw IllegalArgumentException("mode must be a string")
            val mode = try {
                LimitMode.valueOf(rawMode.uppercase())
            } catch (_: IllegalArgumentException) {
                throw IllegalArgumentException("Invalid mode: $rawMode")
            }

            val rawLimit = map["limit"] as? Number
                ?: throw IllegalArgumentException("limit must be a number")
            val limit = rawLimit.toInt().coerceIn(MIN_LIMIT, MAX_LIMIT)

            val graceEnabled = map["graceEnabled"] as? Boolean
                ?: throw IllegalArgumentException("graceEnabled must be a boolean")
            val earnEnabled = map["earnEnabled"] as? Boolean
                ?: throw IllegalArgumentException("earnEnabled must be a boolean")

            return SurfaceLimitConfig(
                mode = mode,
                limit = limit,
                graceEnabled = graceEnabled,
                earnEnabled = earnEnabled
            )
        }
    }
}

data class LimitSettings(
    val reels: SurfaceLimitConfig = SurfaceLimitConfig(limit = SurfaceLimitConfig.DEFAULT_REELS_LIMIT),
    val posts: SurfaceLimitConfig = SurfaceLimitConfig(limit = SurfaceLimitConfig.DEFAULT_POSTS_LIMIT),
    val dailyGoalMinutes: Int = DEFAULT_DAILY_GOAL_MINUTES
) {
    fun clamped(): LimitSettings = copy(
        reels = reels.clamped(),
        posts = posts.clamped(),
        dailyGoalMinutes = dailyGoalMinutes.coerceIn(MIN_DAILY_GOAL_MINUTES, MAX_DAILY_GOAL_MINUTES)
    )

    fun configFor(surface: SurfaceType): SurfaceLimitConfig? = when (surface) {
        SurfaceType.REELS -> reels
        SurfaceType.FEED -> posts
        SurfaceType.UNKNOWN -> null
    }

    fun toMap(): Map<String, Any> = mapOf(
        "reels" to reels.toMap(),
        "posts" to posts.toMap(),
        "dailyGoalMinutes" to dailyGoalMinutes
    )

    companion object {
        const val MIN_DAILY_GOAL_MINUTES = 10
        const val MAX_DAILY_GOAL_MINUTES = 600
        const val DEFAULT_DAILY_GOAL_MINUTES = 60

        fun fromMap(map: Map<*, *>): LimitSettings {
            val reelsMap = map["reels"] as? Map<*, *>
                ?: throw IllegalArgumentException("reels must be a map")
            val postsMap = map["posts"] as? Map<*, *>
                ?: throw IllegalArgumentException("posts must be a map")
            val rawGoal = map["dailyGoalMinutes"] as? Number
                ?: throw IllegalArgumentException("dailyGoalMinutes must be a number")

            return LimitSettings(
                reels = SurfaceLimitConfig.fromMap(reelsMap),
                posts = SurfaceLimitConfig.fromMap(postsMap),
                dailyGoalMinutes = rawGoal.toInt().coerceIn(MIN_DAILY_GOAL_MINUTES, MAX_DAILY_GOAL_MINUTES)
            )
        }
    }
}
