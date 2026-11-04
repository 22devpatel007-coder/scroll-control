package com.devpatel.feedlock.reminder

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.devpatel.feedlock.data.TodoRepository

class TodoActionReceiver : BroadcastReceiver() {
    companion object {
        const val ACTION_DONE = "com.devpatel.feedlock.ACTION_DONE"
        const val ACTION_SNOOZE = "com.devpatel.feedlock.ACTION_SNOOZE"
        const val EXTRA_TODO_ID = "todo_id"
        private val ID_REGEX = Regex("^[A-Za-z0-9-]{1,64}\$")

        fun isValidTodoId(id: String?): Boolean {
            return id != null && ID_REGEX.matches(id)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val pendingResult = goAsync()
        try {
            val action = intent.action ?: return
            val todoId = intent.getStringExtra(EXTRA_TODO_ID)
            if (!isValidTodoId(todoId)) return

            val safeId = todoId!!
            val repo = TodoRepository(context)
            val task = repo.getById(safeId)

            if (task == null) {
                TodoScheduler.cancelNotification(context, safeId)
                return
            }

            when (action) {
                ACTION_DONE -> {
                    repo.setDone(safeId, true)
                    TodoScheduler.cancel(context, safeId)
                    TodoScheduler.cancelNotification(context, safeId)
                }
                ACTION_SNOOZE -> {
                    if (!task.done) {
                        val now = System.currentTimeMillis()
                        val snoozedDue = now + (10 * 60 * 1000L) // 10 minutes
                        val updated = repo.update(
                            id = safeId,
                            title = task.title,
                            priority = task.priority,
                            dueAtMillis = snoozedDue,
                            description = task.description,
                            hasDescription = true
                        )
                        TodoScheduler.cancel(context, safeId)
                        TodoScheduler.schedule(context, updated)
                        TodoScheduler.cancelNotification(context, safeId)
                    }
                }
                else -> {
                    // Ignore unknown actions
                }
            }
        } catch (_: Exception) {
            // Never crash, never log task text
        } finally {
            pendingResult.finish()
        }
    }
}
