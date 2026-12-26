package com.devpatel.feedlock.ideas

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import com.devpatel.feedlock.data.ProjectRepository

class IdeaAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pendingResult = goAsync()
        try {
            when (intent.action) {
                IdeaNotifier.ACTION_LATER -> {
                    IdeaNotifier.cancelReminder(context)
                    IdeaScheduler.snooze(context)
                }
                IdeaScheduler.ACTION_REMINDER -> {
                    val settingsRepo = IdeaSettingsRepository(context)
                    val settings = settingsRepo.load()
                    if (!settings.remindersEnabled) return

                    val isSnooze = intent.getBooleanExtra(IdeaScheduler.EXTRA_IS_SNOOZE, false)
                    if (!isSnooze) {
                        val slot = intent.getIntExtra(IdeaScheduler.EXTRA_SLOT, -1)
                        if (slot in settings.times.indices) {
                            IdeaScheduler.scheduleSlot(context, slot, settings.times[slot])
                        }
                    }

                    val projects = ProjectRepository(context).load().projects
                    val idea = IdeaLogic.pickIdea(projects, settings.lastReminderId)
                    if (idea != null) {
                        settingsRepo.setLastReminderId(idea.id)
                        IdeaNotifier.showReminder(context, idea.id, idea.title)
                    }
                }
            }
        } catch (_: Exception) {
            // Never crash, never log idea or project text
        } finally {
            pendingResult.finish()
        }
    }
}
