package com.devpatel.feedlock.ideas

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import androidx.core.app.RemoteInput
import com.devpatel.feedlock.data.Project
import com.devpatel.feedlock.data.ProjectException
import com.devpatel.feedlock.data.ProjectRepository

class IdeaReplyReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pendingResult = goAsync()
        try {
            val rawText = RemoteInput.getResultsFromIntent(intent)
                ?.getCharSequence(IdeaNotifier.KEY_REPLY_TEXT)
                ?.toString() ?: ""

            val parsed = IdeaLogic.titleAndDetails(rawText)
            if (parsed == null) {
                IdeaNotifier.showCapture(context)
                return
            }

            try {
                val saved = ProjectRepository(context).save(
                    id = null,
                    title = parsed.title,
                    understanding = parsed.understanding,
                    status = Project.STATUS_IDEA,
                    steps = emptyList()
                )
                IdeaNotifier.showCapture(
                    context,
                    statusText = "Saved: ${saved.title}",
                    actionLabel = "Add another"
                )
            } catch (e: ProjectException) {
                val message = if (e.code == "LIMIT") {
                    "Project limit reached"
                } else {
                    "Could not save. Open Feedlock."
                }
                IdeaNotifier.showCapture(
                    context,
                    statusText = message,
                    actionLabel = "Add another"
                )
            } catch (_: Exception) {
                IdeaNotifier.showCapture(
                    context,
                    statusText = "Could not save. Open Feedlock.",
                    actionLabel = "Add another"
                )
            }
        } catch (_: Exception) {
            IdeaNotifier.showCapture(
                context,
                statusText = "Could not save. Open Feedlock.",
                actionLabel = "Add another"
            )
        } finally {
            pendingResult.finish()
        }
    }
}
