package com.devpatel.feedlock.ideas

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.app.RemoteInput
import com.devpatel.feedlock.MainActivity
import com.devpatel.feedlock.channel.PermissionManager

object IdeaNotifier {
    const val CHANNEL_CAPTURE = "idea_capture"
    const val CHANNEL_REMINDER = "idea_reminder"
    const val TAG_CAPTURE = "idea_capture"
    const val TAG_REMINDER = "idea_reminder"
    const val TAG_TEST = "idea_test"
    const val NOTIFICATION_ID = 1
    const val KEY_REPLY_TEXT = "idea_reply_text"
    const val EXTRA_PROJECT_ID = "idea_project_id"
    const val ACTION_REPLY = "com.devpatel.feedlock.ACTION_IDEA_REPLY"
    const val ACTION_LATER = "com.devpatel.feedlock.ACTION_IDEA_LATER"

    private const val REQUEST_CODE_REPLY = 201
    private const val REQUEST_CODE_OPEN_CAPTURE = 202
    private const val REQUEST_CODE_OPEN_REMINDER = 203
    private const val REQUEST_CODE_LATER = 204
    private const val REQUEST_CODE_OPEN_TEST = 205

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return

            val captureChannel = NotificationChannel(
                CHANNEL_CAPTURE,
                "Idea Capture",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                lockscreenVisibility = Notification.VISIBILITY_PRIVATE
            }

            val reminderChannel = NotificationChannel(
                CHANNEL_REMINDER,
                "Idea Reminders",
                NotificationManager.IMPORTANCE_DEFAULT
            ).apply {
                lockscreenVisibility = Notification.VISIBILITY_PRIVATE
            }

            manager.createNotificationChannel(captureChannel)
            manager.createNotificationChannel(reminderChannel)
        }
    }

    fun areNotificationsAllowed(context: Context): Boolean {
        ensureChannels(context)
        if (!PermissionManager.areNotificationsEnabled(context) ||
            !PermissionManager.isGranted(context, PermissionManager.TYPE_NOTIFICATIONS)
        ) {
            return false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
                ?: return false
            val captureChannel = manager.getNotificationChannel(CHANNEL_CAPTURE)
            val reminderChannel = manager.getNotificationChannel(CHANNEL_REMINDER)
            if (captureChannel?.importance == NotificationManager.IMPORTANCE_NONE ||
                reminderChannel?.importance == NotificationManager.IMPORTANCE_NONE
            ) {
                return false
            }
        }
        return true
    }

    fun showCapture(
        context: Context,
        statusText: String? = null,
        actionLabel: String = "Add idea"
    ) {
        if (!hasNotificationPermission(context)) return
        ensureChannels(context)

        val remoteInput = RemoteInput.Builder(KEY_REPLY_TEXT)
            .setLabel("Type idea title")
            .build()

        val replyIntent = Intent(context, IdeaReplyReceiver::class.java).apply {
            action = ACTION_REPLY
            data = Uri.parse("feedlock://idea/reply")
        }
        val replyFlags = (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_MUTABLE
        } else {
            0
        }) or PendingIntent.FLAG_UPDATE_CURRENT
        val replyPendingIntent = PendingIntent.getBroadcast(
            context,
            REQUEST_CODE_REPLY,
            replyIntent,
            replyFlags
        )

        val replyAction = NotificationCompat.Action.Builder(0, actionLabel, replyPendingIntent)
            .addRemoteInput(remoteInput)
            .build()

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            data = Uri.parse("feedlock://idea/open/capture")
        }
        val openPendingIntent = PendingIntent.getActivity(
            context,
            REQUEST_CODE_OPEN_CAPTURE,
            openIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val publicNotification = NotificationCompat.Builder(context, CHANNEL_CAPTURE)
            .setContentTitle("Got an idea?")
            .setContentText("Quick idea capture")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .build()

        val builder = NotificationCompat.Builder(context, CHANNEL_CAPTURE)
            .setContentTitle("Got an idea?")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setPublicVersion(publicNotification)
            .setContentIntent(openPendingIntent)
            .addAction(replyAction)

        if (statusText != null) {
            builder.setContentText(statusText)
        }

        try {
            NotificationManagerCompat.from(context).notify(TAG_CAPTURE, NOTIFICATION_ID, builder.build())
        } catch (_: SecurityException) {
            // Permission may have been revoked between check and notify
        }
    }

    fun cancelCapture(context: Context) {
        try {
            NotificationManagerCompat.from(context).cancel(TAG_CAPTURE, NOTIFICATION_ID)
        } catch (_: Exception) {
        }
    }

    fun showReminder(context: Context, projectId: String, title: String) {
        if (!hasNotificationPermission(context)) return
        ensureChannels(context)

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_PROJECT_ID, projectId)
            data = Uri.parse("feedlock://idea/open/$projectId")
        }
        val openPendingIntent = PendingIntent.getActivity(
            context,
            REQUEST_CODE_OPEN_REMINDER,
            openIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val laterIntent = Intent(context, IdeaAlarmReceiver::class.java).apply {
            action = ACTION_LATER
            data = Uri.parse("feedlock://idea/snooze")
        }
        val laterPendingIntent = PendingIntent.getBroadcast(
            context,
            REQUEST_CODE_LATER,
            laterIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val publicNotification = NotificationCompat.Builder(context, CHANNEL_REMINDER)
            .setContentTitle("Idea reminder")
            .setContentText("You have an idea without details")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .build()

        val notification = NotificationCompat.Builder(context, CHANNEL_REMINDER)
            .setContentTitle(title)
            .setContentText("No details yet")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setAutoCancel(true)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setPublicVersion(publicNotification)
            .setContentIntent(openPendingIntent)
            .addAction(0, "Add details", openPendingIntent)
            .addAction(0, "Later", laterPendingIntent)
            .build()

        try {
            NotificationManagerCompat.from(context).notify(TAG_REMINDER, NOTIFICATION_ID, notification)
        } catch (_: SecurityException) {
            // Permission may have been revoked between check and notify
        }
    }

    fun cancelReminder(context: Context) {
        try {
            NotificationManagerCompat.from(context).cancel(TAG_REMINDER, NOTIFICATION_ID)
        } catch (_: Exception) {
        }
    }

    fun showTest(context: Context): Boolean {
        if (!areNotificationsAllowed(context)) return false
        ensureChannels(context)

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            data = Uri.parse("feedlock://idea/open/test")
        }
        val openPendingIntent = PendingIntent.getActivity(
            context,
            REQUEST_CODE_OPEN_TEST,
            openIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val notification = NotificationCompat.Builder(context, CHANNEL_REMINDER)
            .setContentTitle("Idea reminder test")
            .setContentText("Notifications are working.")
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setAutoCancel(true)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .setContentIntent(openPendingIntent)
            .build()

        return try {
            NotificationManagerCompat.from(context).notify(TAG_TEST, NOTIFICATION_ID, notification)
            true
        } catch (_: SecurityException) {
            false
        }
    }

    private fun hasNotificationPermission(context: Context): Boolean {
        return PermissionManager.isGranted(context, PermissionManager.TYPE_NOTIFICATIONS)
    }
}
