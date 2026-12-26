package com.devpatel.feedlock.ideas

import com.devpatel.feedlock.data.Project
import java.util.Calendar

class IdeaException(val code: String, message: String? = null) : RuntimeException(message ?: code)

data class IdeaTitleAndDetails(
    val title: String,
    val understanding: String
)

object IdeaLogic {
    const val MIN_TIMES = 1
    const val MAX_TIMES = 5
    const val MINUTES_PER_DAY = 1440
    const val MAX_TITLE_LENGTH = 100
    const val MAX_UNDERSTANDING_LENGTH = 2000
    val DEFAULT_TIMES: List<Int> = listOf(600, 840, 1200)
    val EXTRA_SLOT_DEFAULTS: List<Int> = listOf(1020, 1320)

    fun validateTimes(times: List<Int>): List<Int> {
        if (times.size !in MIN_TIMES..MAX_TIMES) {
            throw IdeaException("INVALID_ARG", "Choose between 1 and 5 times.")
        }
        val seen = mutableSetOf<Int>()
        for (minutes in times) {
            if (minutes !in 0 until MINUTES_PER_DAY) {
                throw IdeaException("INVALID_ARG", "Invalid reminder time.")
            }
            if (!seen.add(minutes)) {
                throw IdeaException("INVALID_ARG", "Time already added.")
            }
        }
        return times.sorted()
    }

    fun nextTriggerMillis(nowMillis: Long, minutesOfDay: Int): Long {
        if (minutesOfDay !in 0 until MINUTES_PER_DAY) {
            throw IdeaException("INVALID_ARG", "Invalid reminder time.")
        }
        val cal = Calendar.getInstance()
        cal.timeInMillis = nowMillis
        cal.set(Calendar.HOUR_OF_DAY, minutesOfDay / 60)
        cal.set(Calendar.MINUTE, minutesOfDay % 60)
        cal.set(Calendar.SECOND, 0)
        cal.set(Calendar.MILLISECOND, 0)
        if (cal.timeInMillis <= nowMillis) {
            cal.add(Calendar.DAY_OF_YEAR, 1)
        }
        return cal.timeInMillis
    }

    fun needsDetails(project: Project): Boolean {
        return project.status != Project.STATUS_DONE &&
            project.understanding.isBlank() &&
            project.steps.isEmpty()
    }

    fun pickIdea(projects: List<Project>, lastId: String?): Project? {
        val eligible = projects
            .filter { needsDetails(it) }
            .sortedWith(compareBy<Project> { it.createdAt }.thenBy { it.id })
        if (eligible.isEmpty()) {
            return null
        }
        if (lastId == null) {
            return eligible.first()
        }
        val lastIndex = eligible.indexOfFirst { it.id == lastId }
        return if (lastIndex == -1) {
            eligible.first()
        } else {
            eligible[(lastIndex + 1) % eligible.size]
        }
    }

    fun titleAndDetails(rawText: String): IdeaTitleAndDetails? {
        val trimmed = rawText.trim()
        if (trimmed.isEmpty()) {
            return null
        }
        return if (trimmed.length > MAX_TITLE_LENGTH) {
            IdeaTitleAndDetails(
                title = trimmed.take(MAX_TITLE_LENGTH),
                understanding = trimmed.take(MAX_UNDERSTANDING_LENGTH)
            )
        } else {
            IdeaTitleAndDetails(
                title = trimmed,
                understanding = ""
            )
        }
    }
}
