package com.devpatel.feedlock.data

import android.content.Context
import android.content.SharedPreferences
import org.json.JSONArray
import java.util.UUID

class TodoRepository(
    private val prefs: SharedPreferences,
    private val appContext: Context? = null
) {

    constructor(context: Context) : this(
        context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE),
        context.applicationContext
    )

    companion object {
        const val PREFS_NAME = "feedlock_todos"
        const val KEY_TODOS_JSON = "todos_json"
        const val MAX_TODOS = 200
    }

    @Synchronized
    fun getAll(): List<Todo> {
        return TodoLogic.sortForList(loadTodos())
    }

    @Synchronized
    fun getPendingSorted(): List<Todo> {
        return TodoLogic.sortPending(loadTodos())
    }

    @Synchronized
    fun getById(id: String): Todo? {
        return loadTodos().find { it.id == id }
    }

    @Synchronized
    fun add(title: String, priority: Int, dueAtMillis: Long?, description: String? = null): Todo {
        val validTitle = TodoLogic.validateTitle(title)
        val validPriority = TodoLogic.validatePriority(priority)
        val validDescription = TodoLogic.validateDescription(description)

        val now = System.currentTimeMillis()
        if (dueAtMillis != null && dueAtMillis <= now) {
            throw TodoException("INVALID_DUE", "Due time must be in the future")
        }

        val todos = loadTodos()
        if (todos.size >= MAX_TODOS) {
            throw TodoException("LIMIT_REACHED", "Limit of $MAX_TODOS tasks reached")
        }

        val newTodo = Todo(
            id = UUID.randomUUID().toString(),
            title = validTitle,
            priority = validPriority,
            dueAtMillis = dueAtMillis,
            done = false,
            createdAt = now,
            description = validDescription
        )

        todos.add(newTodo)
        saveTodos(todos)
        return newTodo
    }

    @Synchronized
    fun update(
        id: String,
        title: String,
        priority: Int,
        dueAtMillis: Long?,
        description: String? = null,
        hasDescription: Boolean = false
    ): Todo {
        val validTitle = TodoLogic.validateTitle(title)
        val validPriority = TodoLogic.validatePriority(priority)

        val todos = loadTodos()
        val index = todos.indexOfFirst { it.id == id }
        if (index == -1) {
            throw TodoException("NOT_FOUND", "Task not found")
        }

        val existing = todos[index]
        val now = System.currentTimeMillis()
        if (dueAtMillis != null && dueAtMillis != existing.dueAtMillis && dueAtMillis <= now) {
            throw TodoException("INVALID_DUE", "Due time must be in the future")
        }

        val newDescription = if (hasDescription) {
            TodoLogic.validateDescription(description)
        } else {
            existing.description
        }

        val updated = existing.copy(
            title = validTitle,
            priority = validPriority,
            dueAtMillis = dueAtMillis,
            description = newDescription
        )

        todos[index] = updated
        saveTodos(todos)
        return updated
    }

    @Synchronized
    fun clearDone(): List<String> {
        val todos = loadTodos()
        val doneIds = todos.filter { it.done }.map { it.id }
        if (doneIds.isNotEmpty()) {
            todos.removeAll { it.done }
            saveTodos(todos)
        }
        return doneIds
    }

    @Synchronized
    fun delete(id: String): Boolean {
        val todos = loadTodos()
        val removed = todos.removeAll { it.id == id }
        if (!removed) {
            throw TodoException("NOT_FOUND", "Task not found")
        }
        saveTodos(todos)
        return true
    }

    @Synchronized
    fun setDone(id: String, done: Boolean): Todo {
        val todos = loadTodos()
        val index = todos.indexOfFirst { it.id == id }
        if (index == -1) {
            throw TodoException("NOT_FOUND", "Task not found")
        }

        val existing = todos[index]
        val updated = existing.copy(done = done)
        todos[index] = updated
        saveTodos(todos)
        if (!existing.done && done) {
            try {
                appContext?.let { StatsRepository(it).recordTaskDone() }
            } catch (_: Exception) {
            }
        }
        return updated
    }

    private fun loadTodos(): MutableList<Todo> {
        val jsonString = prefs.getString(KEY_TODOS_JSON, null) ?: return mutableListOf()
        return try {
            val jsonArray = JSONArray(jsonString)
            val list = mutableListOf<Todo>()
            for (i in 0 until jsonArray.length()) {
                val obj = jsonArray.getJSONObject(i)
                list.add(Todo.fromJson(obj))
            }
            list
        } catch (e: Exception) {
            mutableListOf()
        }
    }

    private fun saveTodos(todos: List<Todo>) {
        val jsonArray = JSONArray()
        for (todo in todos) {
            jsonArray.put(todo.toJson())
        }
        prefs.edit().putString(KEY_TODOS_JSON, jsonArray.toString()).apply()
    }
}
