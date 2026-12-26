package com.devpatel.feedlock.ideas

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class IdeaBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        val match = when (action) {
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> true
            else -> false
        }
        if (!match) return

        val pendingResult = goAsync()
        try {
            val settings = IdeaSettingsRepository(context).load()
            if (settings.captureEnabled) {
                IdeaNotifier.showCapture(context)
            }
            if (settings.remindersEnabled) {
                IdeaScheduler.scheduleAll(context)
            }
        } catch (_: Exception) {
            // Never crash on unreadable storage
        } finally {
            pendingResult.finish()
        }
    }
}
