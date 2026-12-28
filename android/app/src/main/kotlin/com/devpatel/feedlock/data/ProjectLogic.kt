package com.devpatel.feedlock.data

data class ProjectStepInput(
    val id: String?,
    val text: String,
    val done: Boolean
)

object ProjectLogic {
    const val MAX_PROJECTS = 50
    const val MAX_TITLE_LENGTH = 100
    const val MAX_UNDERSTANDING_LENGTH = 2000
    const val MAX_STEPS = 20
    const val MAX_STEP_LENGTH = 100

    fun validateTitle(raw: String?): String {
        val trimmed = raw?.trim() ?: ""
        if (trimmed.isEmpty()) {
            throw ProjectException("INVALID_ARG", "Title is required.")
        }
        if (trimmed.length > MAX_TITLE_LENGTH) {
            throw ProjectException("INVALID_ARG", "Title must be at most $MAX_TITLE_LENGTH characters.")
        }
        return trimmed
    }

    fun validateUnderstanding(raw: String?): String {
        val trimmed = raw?.trim() ?: ""
        if (trimmed.length > MAX_UNDERSTANDING_LENGTH) {
            throw ProjectException(
                "INVALID_ARG",
                "Notes must be at most $MAX_UNDERSTANDING_LENGTH characters."
            )
        }
        return trimmed
    }

    fun validateStatus(status: Int?): Int {
        if (status == null || status !in Project.STATUS_IDEA..Project.STATUS_DONE) {
            throw ProjectException("INVALID_ARG", "Invalid project status.")
        }
        return status
    }

    fun validateStepText(raw: String?): String {
        val trimmed = raw?.trim() ?: ""
        if (trimmed.isEmpty()) {
            throw ProjectException("INVALID_ARG", "Step text is required.")
        }
        if (trimmed.length > MAX_STEP_LENGTH) {
            throw ProjectException("INVALID_ARG", "Step must be at most $MAX_STEP_LENGTH characters.")
        }
        return trimmed
    }

    fun validateSteps(steps: List<ProjectStepInput>): List<ProjectStepInput> {
        if (steps.size > MAX_STEPS) {
            throw ProjectException("LIMIT", "You can add at most $MAX_STEPS steps.")
        }
        return steps.map { it.copy(text = validateStepText(it.text)) }
    }

    fun sortProjects(projects: List<Project>, activeId: String?): List<Project> {
        return projects.sortedWith(
            compareByDescending<Project> { activeId != null && it.id == activeId }
                .thenByDescending { it.createdAt }
        )
    }

    fun nextStep(project: Project): ProjectStep? {
        return project.steps.firstOrNull { !it.done }
    }

    fun applyTaskState(
        data: ProjectData,
        doneIds: Set<String>,
        existingIds: Set<String>
    ): ProjectData {
        var anyChanged = false
        val updatedProjects = data.projects.map { project ->
            var projectChanged = false
            val updatedSteps = project.steps.map { step ->
                val taskId = step.taskId ?: return@map step
                when {
                    taskId !in existingIds -> {
                        projectChanged = true
                        step.copy(taskId = null)
                    }
                    taskId in doneIds && !step.done -> {
                        projectChanged = true
                        step.copy(done = true)
                    }
                    else -> step
                }
            }
            if (projectChanged) {
                anyChanged = true
                project.copy(steps = updatedSteps)
            } else {
                project
            }
        }
        return if (anyChanged) data.copy(projects = updatedProjects) else data
    }

    fun applyActiveRules(data: ProjectData, activeId: String?): ProjectData {
        if (activeId == null) {
            return data.copy(activeId = null)
        }
        val index = data.projects.indexOfFirst { it.id == activeId }
        if (index == -1) {
            throw ProjectException("NOT_FOUND", "Project not found.")
        }
        val target = data.projects[index]
        if (target.status == Project.STATUS_DONE) {
            throw ProjectException("INVALID_ARG", "A done project cannot be active.")
        }
        val updatedProjects = if (target.status == Project.STATUS_BUILDING) {
            data.projects
        } else {
            data.projects.toMutableList().apply {
                this[index] = target.copy(status = Project.STATUS_BUILDING)
            }
        }
        return data.copy(activeId = activeId, projects = updatedProjects)
    }

    fun autoActiveIdOnCreate(data: ProjectData, created: Project): String? {
        val currentActive = data.activeId?.let { id ->
            data.projects.firstOrNull { it.id == id }
        }
        if (currentActive != null && currentActive.status != Project.STATUS_DONE) {
            return data.activeId
        }
        return if (created.status == Project.STATUS_BUILDING) created.id else null
    }
}
