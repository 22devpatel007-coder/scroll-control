package com.devpatel.feedlock.data

import org.json.JSONObject

data class Todo(
    val id: String,
    val title: String,
    val priority: Int,
    val dueAtMillis: Long?,
    val done: Boolean,
    val createdAt: Long,
    val description: String = ""
) {
    fun toJson(): JSONObject = JSONObject().apply {
        put("id", id)
        put("title", title)
        put("priority", priority)
        if (dueAtMillis != null) {
            put("dueAtMillis", dueAtMillis)
        } else {
            put("dueAtMillis", JSONObject.NULL)
        }
        put("done", done)
        put("createdAt", createdAt)
        put("description", description)
    }

    fun toMap(): Map<String, Any?> = mapOf(
        "id" to id,
        "title" to title,
        "priority" to priority,
        "dueAtMillis" to dueAtMillis,
        "done" to done,
        "createdAt" to createdAt,
        "description" to description
    )

    companion object {
        fun fromJson(json: JSONObject): Todo {
            val id = json.getString("id")
            val title = json.getString("title")
            val priority = json.getInt("priority")
            val dueAtMillis = if (json.has("dueAtMillis") && !json.isNull("dueAtMillis")) {
                json.getLong("dueAtMillis")
            } else {
                null
            }
            val done = json.getBoolean("done")
            val createdAt = json.getLong("createdAt")
            val description = json.optString("description", "")
            return Todo(id, title, priority, dueAtMillis, done, createdAt, description)
        }
    }
}
