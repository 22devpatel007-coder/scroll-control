package com.devpatel.feedlock.data

import kotlin.math.roundToInt

enum class SharePeriod(val wireValue: String, val dayCount: Int) {
    DAILY("daily", 1),
    WEEKLY("weekly", 7),
    MONTHLY("monthly", 30);

    companion object {
        fun fromWire(raw: String?): SharePeriod? = when (raw) {
            DAILY.wireValue -> DAILY
            WEEKLY.wireValue -> WEEKLY
            MONTHLY.wireValue -> MONTHLY
            else -> null
        }
    }
}

data class ShareCardDay(
    val used: Int?,
    val focus: Boolean
) {
    fun toMap(): Map<String, Any?> = mapOf(
        "used" to used,
        "focus" to focus
    )
}

data class ShareCardData(
    val streak: Int,
    val savedMinutes: Int?,
    val usedMinutes: Int?,
    val spentMinutes: Int?,
    val recordedDays: Int,
    val focusDays: Int,
    val days: List<ShareCardDay>,
    val reference: Int,
    val tasksDone: Int,
    val stepsDone: Int?,
    val stepsTotal: Int?,
    val level: Int
) {
    fun toMap(): Map<String, Any?> = mapOf(
        "streak" to streak,
        "savedMinutes" to savedMinutes,
        "usedMinutes" to usedMinutes,
        "spentMinutes" to spentMinutes,
        "recordedDays" to recordedDays,
        "focusDays" to focusDays,
        "days" to days.map { it.toMap() },
        "reference" to reference,
        "tasksDone" to tasksDone,
        "stepsDone" to stepsDone,
        "stepsTotal" to stepsTotal,
        "level" to level
    )
}

object ShareCardLogic {
    const val MIN_DAYS_FOR_SAVED = 14
    const val BASELINE_DAYS = 7

    fun compute(
        recordedDays: List<DayStats>,
        settings: LimitSettings,
        projectData: ProjectData,
        bestLevel: Int,
        todayKey: String,
        period: SharePeriod = SharePeriod.WEEKLY,
        storedBaseline: Int? = null
    ): ShareCardData {
        val goalMinutes = settings.dailyGoalMinutes.coerceIn(
            LimitSettings.MIN_DAILY_GOAL_MINUTES,
            LimitSettings.MAX_DAILY_GOAL_MINUTES
        )
        val hasValidToday = StatsLogic.parseDayKey(todayKey) != null
        val recorded = if (hasValidToday) {
            recordedDays
                .filter {
                    StatsLogic.parseDayKey(it.dayKey) != null &&
                        it.dayKey <= todayKey &&
                        StatsLogic.isRecorded(it)
                }
                .sortedBy { it.dayKey }
        } else {
            emptyList()
        }
        val completedRecorded = recorded.filter { it.dayKey < todayKey }
        val completedRecordedByKey = completedRecorded.associateBy { it.dayKey }

        val streak = if (hasValidToday) {
            InsightsLogic.computeStreak(recorded, goalMinutes, todayKey)
        } else {
            0
        }

        val windowKeys = HashSet<String>(period.dayCount)
        val days = (period.dayCount downTo 1).map { offset ->
            val key = if (hasValidToday) StatsLogic.shiftDayKey(todayKey, -offset) else null
            if (key == null) {
                ShareCardDay(used = null, focus = false)
            } else {
                windowKeys.add(key)
                val rec = completedRecordedByKey[key]
                if (rec == null) {
                    ShareCardDay(used = null, focus = false)
                } else {
                    val used = toMinutes(rec.scrollMillis)
                    ShareCardDay(used = used, focus = rec.monitored && used <= goalMinutes)
                }
            }
        }

        val focusDays = days.count { it.focus }
        val windowRecorded = completedRecorded.filter { it.dayKey in windowKeys }
        val usedMinutes = if (period == SharePeriod.DAILY) days.firstOrNull()?.used else null

        val baseline = storedBaseline ?: computeInitialBaseline(recorded, todayKey)
        val reference = baseline ?: goalMinutes

        val spentMinutes = if (windowRecorded.isEmpty()) {
            null
        } else {
            windowRecorded.sumOf { d -> toMinutes(d.scrollMillis) }
        }

        val savedMinutes = if (spentMinutes != null) {
            maxOf(0, goalMinutes * windowRecorded.size - spentMinutes)
        } else {
            null
        }

        val tasksDone = windowRecorded.sumOf { it.tasksDone }

        val activeProject = projectData.activeId?.let { id ->
            projectData.projects.firstOrNull { it.id == id }
        }
        val stepsDone: Int?
        val stepsTotal: Int?
        if (activeProject != null && activeProject.steps.isNotEmpty()) {
            stepsDone = activeProject.steps.count { it.done }
            stepsTotal = activeProject.steps.size
        } else {
            stepsDone = null
            stepsTotal = null
        }

        val retainedTasksDone = recorded.sumOf { it.tasksDone }
        val points = 3 * focusDays + retainedTasksDone + (stepsDone ?: 0)
        val computedLevel = 1 + (points / 10)
        val level = maxOf(1, bestLevel, computedLevel)

        return ShareCardData(
            streak = streak,
            savedMinutes = savedMinutes,
            usedMinutes = usedMinutes,
            spentMinutes = spentMinutes,
            recordedDays = recorded.size,
            focusDays = focusDays,
            days = days,
            reference = reference,
            tasksDone = tasksDone,
            stepsDone = stepsDone,
            stepsTotal = stepsTotal,
            level = level
        )
    }

    fun computeInitialBaseline(
        recordedDays: List<DayStats>,
        todayKey: String
    ): Int? {
        if (StatsLogic.parseDayKey(todayKey) == null) return null
        val recorded = recordedDays
            .filter {
                StatsLogic.parseDayKey(it.dayKey) != null &&
                    it.dayKey <= todayKey &&
                    StatsLogic.isRecorded(it)
            }
            .sortedBy { it.dayKey }
        if (recorded.size < BASELINE_DAYS) return null
        return recorded
            .take(BASELINE_DAYS)
            .map { toMinutes(it.scrollMillis) }
            .average()
            .roundToInt()
    }

    private fun toMinutes(scrollMillis: Long): Int =
        (scrollMillis.coerceAtLeast(0L) / 60_000L).toInt()
}
