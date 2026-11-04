package com.devpatel.feedlock

import android.content.Intent
import android.os.Bundle
import com.devpatel.feedlock.channel.MethodChannelHandler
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
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIntent(intent)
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
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            MethodChannelHandler.CHANNEL_NAME
        ).setMethodCallHandler(MethodChannelHandler(this))
    }
}
