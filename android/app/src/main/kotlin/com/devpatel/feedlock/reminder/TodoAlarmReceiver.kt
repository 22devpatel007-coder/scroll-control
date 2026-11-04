package com.devpatel.feedlock.reminder

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.devpatel.feedlock.MainActivity
import com.devpatel.feedlock.data.TodoRepository

class TodoAlarmReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val todoId = intent.getStringExtra(TodoScheduler.EXTRA_TODO_ID) ?: return
        val repo = TodoRepository(context)
        val todo = repo.getById(todoId) ?: return

        if (todo.done) {
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val permissionGranted = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
            if (!permissionGranted) {
                return
            }
        }

        ensureNotificationChannel(context)

        val openAppIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(TodoScheduler.EXTRA_TODO_ID, todo.id)
            data = Uri.parse("feedlock://todo/${todo.id}/details")
        }
        val detailsPendingIntent = PendingIntent.getActivity(
            context,
            (todo.id + "_details").hashCode(),
            openAppIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val doneIntent = Intent(context, TodoActionReceiver::class.java).apply {
            action = TodoActionReceiver.ACTION_DONE
            putExtra(TodoActionReceiver.EXTRA_TODO_ID, todo.id)
            data = Uri.parse("feedlock://todo/${todo.id}/done")
        }
        val donePendingIntent = PendingIntent.getBroadcast(
            context,
            (todo.id + "_done").hashCode(),
            doneIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val snoozeIntent = Intent(context, TodoActionReceiver::class.java).apply {
            action = TodoActionReceiver.ACTION_SNOOZE
            putExtra(TodoActionReceiver.EXTRA_TODO_ID, todo.id)
            data = Uri.parse("feedlock://todo/${todo.id}/snooze")
        }
        val snoozePendingIntent = PendingIntent.getBroadcast(
            context,
            (todo.id + "_snooze").hashCode(),
            snoozeIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val publicNotification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setContentTitle("Task due")
            .setContentText("You have a task due")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .build()

        val bigText = if (todo.description.isNotBlank()) todo.description else todo.title

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setContentTitle("Task due")
            .setContentText(todo.title)
            .setStyle(NotificationCompat.BigTextStyle().bigText(bigText))
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setAutoCancel(true)
            .setContentIntent(detailsPendingIntent)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPublicVersion(publicNotification)
            .addAction(0, "Done", donePendingIntent)
            .addAction(0, "Snooze 10 min", snoozePendingIntent)
            .addAction(0, "Details", detailsPendingIntent)
            .build()

        try {
            NotificationManagerCompat.from(context).notify(todo.id.hashCode(), notification)
        } catch (e: SecurityException) {
            // Respect Problem 12: task still works without notifications
        }
    }

    private fun ensureNotificationChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Task Reminders",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                description = "Notifications for due task reminders"
            }
            manager?.createNotificationChannel(channel)
        }
    }

    companion object {
        const val CHANNEL_ID = "todo_reminders"
    }
}
