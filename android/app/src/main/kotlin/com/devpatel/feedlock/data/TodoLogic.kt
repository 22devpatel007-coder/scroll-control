package com.devpatel.feedlock.data

class TodoException(val code: String, message: String? = null) : RuntimeException(message ?: code)

object TodoLogic {
    const val MAX_TITLE_LENGTH = 100
    const val MAX_DESC_LENGTH = 500

    fun validateDescription(raw: String?): String {
        val trimmed = raw?.trim() ?: ""
        if (trimmed.length > MAX_DESC_LENGTH) {
            throw TodoException("INVALID_DESC", "Description exceeds $MAX_DESC_LENGTH characters")
        }
        return trimmed
    }

    fun validateTitle(title: String?): String {
        val trimmed = title?.trim() ?: ""
        if (trimmed.isEmpty()) {
            throw TodoException("INVALID_TITLE", "Title cannot be empty")
        }
        if (trimmed.length > MAX_TITLE_LENGTH) {
            throw TodoException("INVALID_TITLE", "Title exceeds $MAX_TITLE_LENGTH characters")
        }
        return trimmed
    }

    fun validatePriority(priority: Int?): Int {
        if (priority == null || priority !in 0..2) {
            throw TodoException("INVALID_PRIORITY", "Priority must be 0 (High), 1 (Medium), or 2 (Low)")
        }
        return priority
    }

    fun sortPending(todos: List<Todo>): List<Todo> {
        val comparator = Comparator<Todo> { a, b ->
            val priorityCmp = a.priority.compareTo(b.priority)
            if (priorityCmp != 0) return@Comparator priorityCmp

            val dueA = a.dueAtMillis
            val dueB = b.dueAtMillis
            val dueCmp = when {
                dueA == null && dueB == null -> 0
                dueA == null -> 1
                dueB == null -> -1
                else -> dueA.compareTo(dueB)
            }
            if (dueCmp != 0) return@Comparator dueCmp

            a.createdAt.compareTo(b.createdAt)
        }

        return todos.filter { !it.done }.sortedWith(comparator)
    }

    fun sortForList(todos: List<Todo>): List<Todo> {
        val pending = sortPending(todos)
        val done = todos.filter { it.done }.sortedByDescending { it.createdAt }
        return pending + done
    }
}
