package com.devpatel.feedlock.data

import org.json.JSONArray
import org.json.JSONObject

class ProjectException(val code: String, message: String? = null) : RuntimeException(message ?: code)

data class ProjectStep(
    val id: String,
    val text: String,
    val done: Boolean = false,
    val taskId: String? = null
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("text", text)
        put("done", done)
        if (taskId != null) {
            put("taskId", taskId)
        } else {
            put("taskId", JSONObject.NULL)
        }
    }

    fun toMap(taskPending: Boolean = false): Map<String, Any?> = mapOf(
        "id" to id,
        "text" to text,
        "done" to done,
        "taskPending" to taskPending
    )

    companion object {
        fun fromJson(json: JSONObject): ProjectStep {
            val id = json.getString("id")
            val text = json.getString("text")
            val done = json.getBoolean("done")
            val taskId = if (json.has("taskId") && !json.isNull("taskId")) {
                json.getString("taskId").takeIf { it.isNotEmpty() }
            } else {
                null
            }
            return ProjectStep(id, text, done, taskId)
        }
    }
}

data class Project(
    val id: String,
    val title: String,
    val understanding: String = "",
    val status: Int = STATUS_IDEA,
    val createdAt: Long = 0L,
    val steps: List<ProjectStep> = emptyList()
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("title", title)
        put("understanding", understanding)
        put("status", status)
        put("createdAt", createdAt)
        val stepsArray = JSONArray()
        for (step in steps) {
            stepsArray.put(step.toJson())
        }
        put("steps", stepsArray)
    }

    fun toMap(pendingTaskIds: Set<String> = emptySet()): Map<String, Any?> = mapOf(
        "id" to id,
        "title" to title,
        "understanding" to understanding,
        "status" to status,
        "createdAt" to createdAt,
        "steps" to steps.map { it.toMap(it.taskId != null && it.taskId in pendingTaskIds) }
    )

    companion object {
        const val STATUS_IDEA = 0
        const val STATUS_BUILDING = 1
        const val STATUS_DONE = 2

        fun fromJson(json: JSONObject): Project {
            val id = json.getString("id")
            val title = json.getString("title")
            val understanding = json.optString("understanding", "")
            val status = json.getInt("status")
            val createdAt = json.getLong("createdAt")
            val steps = mutableListOf<ProjectStep>()
            if (json.has("steps") && !json.isNull("steps")) {
                val stepsArray = json.getJSONArray("steps")
                for (i in 0 until stepsArray.length()) {
                    steps.add(ProjectStep.fromJson(stepsArray.getJSONObject(i)))
                }
            }
            return Project(id, title, understanding, status, createdAt, steps)
        }
    }
}

data class ProjectData(
    val activeId: String? = null,
    val projects: List<Project> = emptyList()
) {
    fun toJson(): JSONObject = JSONObject().apply {
        if (activeId != null) {
            put("activeId", activeId)
        } else {
            put("activeId", JSONObject.NULL)
        }
        val projectsArray = JSONArray()
        for (project in projects) {
            projectsArray.put(project.toJson())
        }
        put("projects", projectsArray)
    }

    fun toMap(pendingTaskIds: Set<String> = emptySet()): Map<String, Any?> = mapOf(
        "activeId" to activeId,
        "projects" to projects.map { it.toMap(pendingTaskIds) }
    )

    companion object {
        fun fromJson(json: JSONObject): ProjectData {
            val activeId = if (json.has("activeId") && !json.isNull("activeId")) {
                json.getString("activeId").takeIf { it.isNotEmpty() }
            } else {
                null
            }
            val projectsArray = json.getJSONArray("projects")
            val projects = mutableListOf<Project>()
            for (i in 0 until projectsArray.length()) {
                projects.add(Project.fromJson(projectsArray.getJSONObject(i)))
            }
            return ProjectData(activeId, projects)
        }
    }
}
