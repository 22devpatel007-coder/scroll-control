package com.devpatel.feedlock

import android.content.Intent
import android.os.Bundle
import com.devpatel.feedlock.channel.MethodChannelHandler
import com.devpatel.feedlock.ideas.IdeaNotifier
import com.devpatel.feedlock.ideas.IdeaScheduler
import com.devpatel.feedlock.ideas.IdeaSettingsRepository
import com.devpatel.feedlock.reminder.TodoActionReceiver
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        @Volatile
        private var pendingLaunchTodoId: String? = null

        @Synchronized
        fun consumeLaunchTodoId(): String? {
            val id = pendingLaunchTodoId
            pendingLaunchTodoId = null
            return id
        }

        @Synchronized
        fun setPendingLaunchTodoId(id: String?) {
            pendingLaunchTodoId = id
        }

        @Volatile
        private var pendingLaunchIdeaId: String? = null

        @Synchronized
        fun consumeLaunchIdeaId(): String? {
            val id = pendingLaunchIdeaId
            pendingLaunchIdeaId = null
            return id
        }

        @Synchronized
        fun setPendingLaunchIdeaId(id: String?) {
            pendingLaunchIdeaId = id
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIntent(intent)
        try {
            val ideaSettings = IdeaSettingsRepository(applicationContext).load()
            if (ideaSettings.captureEnabled) {
                IdeaNotifier.showCapture(applicationContext)
            }
            if (ideaSettings.remindersEnabled) {
                IdeaScheduler.scheduleAll(applicationContext)
            }
        } catch (_: Exception) {
            // Never crash on unreadable idea settings
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIntent(intent)
    }

    private fun handleIntent(intent: Intent?) {
        val id = intent?.getStringExtra(TodoActionReceiver.EXTRA_TODO_ID)
        if (TodoActionReceiver.isValidTodoId(id)) {
            setPendingLaunchTodoId(id)
        }
        val ideaId = intent?.getStringExtra(IdeaNotifier.EXTRA_PROJECT_ID)
        if (TodoActionReceiver.isValidTodoId(ideaId)) {
            setPendingLaunchIdeaId(ideaId)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            MethodChannelHandler.CHANNEL_NAME
        ).setMethodCallHandler(MethodChannelHandler(this))
    }
}
