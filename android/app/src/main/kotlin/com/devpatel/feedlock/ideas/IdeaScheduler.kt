package com.devpatel.feedlock.ideas

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri

object IdeaScheduler {
    const val EXTRA_SLOT = "idea_slot"
    const val EXTRA_IS_SNOOZE = "idea_is_snooze"
    const val ACTION_REMINDER = "com.devpatel.feedlock.ACTION_IDEA_REMINDER"
    const val SNOOZE_MINUTES = 60L

    private const val REQUEST_CODE_SNOOZE = 100

    fun scheduleAll(context: Context) {
        cancelAlarms(context)
        try {
            val settings = IdeaSettingsRepository(context).load()
            if (!settings.remindersEnabled) return
            settings.times.forEachIndexed { index, minutes ->
                scheduleSlot(context, index, minutes)
            }
        } catch (_: IdeaException) {
            // Never crash on unreadable settings
        } catch (_: Exception) {
            // Never crash on startup or receivers
        }
    }

    fun scheduleSlot(context: Context, slot: Int, minutesOfDay: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val triggerAt = IdeaLogic.nextTriggerMillis(System.currentTimeMillis(), minutesOfDay)
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            slot,
            slotIntent(context, slot),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pendingIntent)
    }

    fun snooze(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val triggerAt = System.currentTimeMillis() + SNOOZE_MINUTES * 60_000L
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            REQUEST_CODE_SNOOZE,
            snoozeIntent(context),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pendingIntent)
    }

    fun cancelAll(context: Context) {
        cancelAlarms(context)
        IdeaNotifier.cancelReminder(context)
    }

    fun nextReminderAtMillis(
        settings: IdeaSettingsData,
        nowMillis: Long = System.currentTimeMillis()
    ): Long? {
        if (!settings.remindersEnabled || settings.times.isEmpty()) {
            return null
        }
        return settings.times.minOfOrNull { IdeaLogic.nextTriggerMillis(nowMillis, it) }
    }

    private fun cancelAlarms(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        for (slot in 0 until IdeaLogic.MAX_TIMES) {
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                slot,
                slotIntent(context, slot),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_NO_CREATE
            )
            if (pendingIntent != null) {
                alarmManager.cancel(pendingIntent)
                pendingIntent.cancel()
            }
        }
        val snoozePendingIntent = PendingIntent.getBroadcast(
            context,
            REQUEST_CODE_SNOOZE,
            snoozeIntent(context),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_NO_CREATE
        )
        if (snoozePendingIntent != null) {
            alarmManager.cancel(snoozePendingIntent)
            snoozePendingIntent.cancel()
        }
    }

    private fun slotIntent(context: Context, slot: Int): Intent {
        return Intent(context, IdeaAlarmReceiver::class.java).apply {
            action = ACTION_REMINDER
            data = Uri.parse("feedlock://idea/reminder/$slot")
            putExtra(EXTRA_SLOT, slot)
            putExtra(EXTRA_IS_SNOOZE, false)
        }
    }

    private fun snoozeIntent(context: Context): Intent {
        return Intent(context, IdeaAlarmReceiver::class.java).apply {
            action = ACTION_REMINDER
            data = Uri.parse("feedlock://idea/snooze")
            putExtra(EXTRA_IS_SNOOZE, true)
        }
    }
}
