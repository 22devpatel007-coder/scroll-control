package com.devpatel.feedlock.reminder

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationManagerCompat
import com.devpatel.feedlock.data.Todo
import com.devpatel.feedlock.data.TodoRepository

object TodoScheduler {

    const val EXTRA_TODO_ID = "todo_id"

    fun schedule(context: Context, todo: Todo) {
        val dueAt = todo.dueAtMillis ?: return
        if (todo.done || dueAt <= System.currentTimeMillis()) {
            return
        }

        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, TodoAlarmReceiver::class.java).apply {
            putExtra(EXTRA_TODO_ID, todo.id)
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            todo.id.hashCode(),
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarmManager.canScheduleExactAlarms()) {
                alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, dueAt, pendingIntent)
            } else {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, dueAt, pendingIntent)
            }
        } catch (e: SecurityException) {
            alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, dueAt, pendingIntent)
        }
    }

    fun cancel(context: Context, id: String) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val intent = Intent(context, TodoAlarmReceiver::class.java)
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            id.hashCode(),
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_NO_CREATE
        )
        if (pendingIntent != null) {
            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
        }
    }

    fun cancelNotification(context: Context, id: String) {
        try {
            NotificationManagerCompat.from(context).cancel(id.hashCode())
        } catch (_: Exception) {}
    }

    fun rescheduleAll(context: Context) {
        val repo = TodoRepository(context)
        val pending = repo.getPendingSorted()
        for (todo in pending) {
            schedule(context, todo)
        }
    }
}
