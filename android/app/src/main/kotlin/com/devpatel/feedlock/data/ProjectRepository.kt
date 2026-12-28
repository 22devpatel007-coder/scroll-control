package com.devpatel.feedlock.data

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONObject
import java.util.UUID

class ProjectRepository(private val prefs: SharedPreferences) {

    constructor(context: Context) : this(
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
    )

    companion object {
        const val PREFS_NAME = "feedlock_projects"
        const val KEY_PROJECTS_JSON = "projects_json"
    }

    @Synchronized
    fun load(): ProjectData {
        val jsonString = prefs.getString(KEY_PROJECTS_JSON, null)
        if (jsonString.isNullOrBlank()) {
            return ProjectData()
        }
        return try {
            ProjectData.fromJson(JSONObject(jsonString))
        } catch (_: Exception) {
            throw ProjectException("STORAGE", "Couldn't read saved projects.")
        }
    }

    @Synchronized
    fun save(
        id: String?,
        title: String,
        understanding: String,
        status: Int,
        steps: List<ProjectStepInput>
    ): Project {
        val validTitle = ProjectLogic.validateTitle(title)
        val validUnderstanding = ProjectLogic.validateUnderstanding(understanding)
        val validStatus = ProjectLogic.validateStatus(status)
        val validSteps = ProjectLogic.validateSteps(steps)

        val data = load()
        val updatedProjects = data.projects.toMutableList()

        if (id.isNullOrBlank()) {
            if (updatedProjects.size >= ProjectLogic.MAX_PROJECTS) {
                throw ProjectException(
                    "LIMIT",
                    "You can save at most ${ProjectLogic.MAX_PROJECTS} projects."
                )
            }
            val newSteps = validSteps.map { input ->
                ProjectStep(
                    id = UUID.randomUUID().toString(),
                    text = input.text,
                    done = input.done,
                    taskId = null
                )
            }
            val created = Project(
                id = UUID.randomUUID().toString(),
                title = validTitle,
                understanding = validUnderstanding,
                status = validStatus,
                createdAt = System.currentTimeMillis(),
                steps = newSteps
            )
            val newActiveId = ProjectLogic.autoActiveIdOnCreate(data, created)
            updatedProjects.add(created)
            write(data.copy(activeId = newActiveId, projects = updatedProjects))
            return created
        }

        val index = updatedProjects.indexOfFirst { it.id == id }
        if (index == -1) {
            throw ProjectException("NOT_FOUND", "Project not found.")
        }
        val existing = updatedProjects[index]
        val existingStepsById = existing.steps.associateBy { it.id }
        val usedStepIds = mutableSetOf<String>()
        val mergedSteps = validSteps.map { input ->
            val matched = input.id
                ?.takeIf { it.isNotBlank() && it !in usedStepIds }
                ?.let { existingStepsById[it] }
            if (matched != null) {
                usedStepIds.add(matched.id)
                ProjectStep(
                    id = matched.id,
                    text = input.text,
                    done = input.done,
                    taskId = matched.taskId
                )
            } else {
                ProjectStep(
                    id = UUID.randomUUID().toString(),
                    text = input.text,
                    done = input.done,
                    taskId = null
                )
            }
        }
        val updated = existing.copy(
            title = validTitle,
            understanding = validUnderstanding,
            status = validStatus,
            steps = mergedSteps
        )
        updatedProjects[index] = updated
        val newActiveId = if (data.activeId == existing.id && validStatus == Project.STATUS_DONE) {
            null
        } else {
            data.activeId
        }
        write(ProjectData(activeId = newActiveId, projects = updatedProjects))
        return updated
    }

    @Synchronized
    fun delete(id: String): Boolean {
        val data = load()
        val updatedProjects = data.projects.filterNot { it.id == id }
        if (updatedProjects.size == data.projects.size) {
            throw ProjectException("NOT_FOUND", "Project not found.")
        }
        val newActiveId = if (data.activeId == id) null else data.activeId
        write(ProjectData(activeId = newActiveId, projects = updatedProjects))
        return true
    }

    @Synchronized
    fun setActive(id: String?): Boolean {
        val data = load()
        val updated = ProjectLogic.applyActiveRules(data, id)
        write(updated)
        return true
    }

    @Synchronized
    fun setStepDone(projectId: String, stepId: String, done: Boolean): Project {
        val data = load()
        val projectIndex = data.projects.indexOfFirst { it.id == projectId }
        if (projectIndex == -1) {
            throw ProjectException("NOT_FOUND", "Project not found.")
        }
        val project = data.projects[projectIndex]
        val stepIndex = project.steps.indexOfFirst { it.id == stepId }
        if (stepIndex == -1) {
            throw ProjectException("NOT_FOUND", "Step not found.")
        }
        val updatedSteps = project.steps.toMutableList()
        updatedSteps[stepIndex] = updatedSteps[stepIndex].copy(done = done)
        val updatedProject = project.copy(steps = updatedSteps)
        val updatedProjects = data.projects.toMutableList()
        updatedProjects[projectIndex] = updatedProject
        write(data.copy(projects = updatedProjects))
        return updatedProject
    }

    @Synchronized
    fun linkTask(projectId: String, stepId: String, taskId: String?): Project {
        val data = load()
        val projectIndex = data.projects.indexOfFirst { it.id == projectId }
        if (projectIndex == -1) {
            throw ProjectException("NOT_FOUND", "Project not found.")
        }
        val project = data.projects[projectIndex]
        val stepIndex = project.steps.indexOfFirst { it.id == stepId }
        if (stepIndex == -1) {
            throw ProjectException("NOT_FOUND", "Step not found.")
        }
        val updatedSteps = project.steps.toMutableList()
        updatedSteps[stepIndex] = updatedSteps[stepIndex].copy(taskId = taskId)
        val updatedProject = project.copy(steps = updatedSteps)
        val updatedProjects = data.projects.toMutableList()
        updatedProjects[projectIndex] = updatedProject
        write(data.copy(projects = updatedProjects))
        return updatedProject
    }

    @Synchronized
    fun applyTaskState(doneIds: Set<String>, existingIds: Set<String>): ProjectData {
        val data = load()
        val updated = ProjectLogic.applyTaskState(data, doneIds, existingIds)
        if (updated != data) {
            write(updated)
        }
        return updated
    }

    private fun write(data: ProjectData) {
        try {
            prefs.edit().putString(KEY_PROJECTS_JSON, data.toJson().toString()).apply()
        } catch (_: Exception) {
            throw ProjectException("STORAGE", "Couldn't save projects.")
        }
    }
}
