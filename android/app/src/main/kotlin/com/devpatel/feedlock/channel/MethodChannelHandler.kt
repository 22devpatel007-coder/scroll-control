package com.devpatel.feedlock.channel

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.app.Activity
import androidx.core.content.ContextCompat
import android.provider.Settings
import com.devpatel.feedlock.MainActivity
import com.devpatel.feedlock.data.InsightsLogic
import com.devpatel.feedlock.data.LimitSettings
import com.devpatel.feedlock.data.LimitsRepository
import com.devpatel.feedlock.data.PrefsRepository
import com.devpatel.feedlock.data.SettingsRepository
import com.devpatel.feedlock.data.StatsLogic
import com.devpatel.feedlock.data.StatsRepository
import com.devpatel.feedlock.data.TodoException
import com.devpatel.feedlock.data.TodoRepository
import com.devpatel.feedlock.reminder.TodoScheduler
import com.devpatel.feedlock.service.MonitorForegroundService
import com.devpatel.feedlock.service.WatchdogWorker
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import android.os.SystemClock

/**
 * Single MethodChannel entry point: com.devpatel.feedlock/monitor
 * Handles permission checks, monitoring/dashboard calls, and Todo operations from Flutter.
 */
class MethodChannelHandler(private val activity: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.devpatel.feedlock/monitor"
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkPermission" -> {
                val type = call.argument<String>("type")
                if (type == null) {
                    result.error("INVALID_ARGS", "Missing 'type' argument", null)
                    return
                }
                result.success(PermissionManager.isGranted(activity, type))
            }
            "checkAllPermissions" -> {
                result.success(PermissionManager.allGranted(activity))
            }
            "requestPermission" -> {
                val type = call.argument<String>("type")
                if (type == null) {
                    result.error("INVALID_ARGS", "Missing 'type' argument", null)
                    return
                }
                PermissionManager.request(activity, type)
                result.success(null)
            }
            "startMonitoring" -> {
                val intent = Intent(activity, MonitorForegroundService::class.java)
                ContextCompat.startForegroundService(activity, intent)
                WatchdogWorker.schedule(activity.applicationContext)
                result.success(null)
            }
            "stopMonitoring" -> {
                activity.stopService(Intent(activity, MonitorForegroundService::class.java))
                WatchdogWorker.cancel(activity.applicationContext)
                result.success(null)
            }
            "getDashboardState" -> {
                val prefs = PrefsRepository(activity.applicationContext)

                val sessionStart = prefs.getSessionStartElapsed()
                val currentSessionMillis = if (sessionStart != PrefsRepository.NO_SESSION) {
                    SystemClock.elapsedRealtime() - sessionStart
                } else 0L

                val cooldownActive = prefs.isCooldownActive()
                val cooldownRemainingMillis = if (cooldownActive) {
                    prefs.getCooldownEndElapsed() - SystemClock.elapsedRealtime()
                } else 0L

                val state = mapOf(
                    "isMonitoring" to isServiceRunning(activity, MonitorForegroundService::class.java),
                    "todayUsageMillis" to prefs.getTodayUsageMillis(),
                    "currentSessionMillis" to currentSessionMillis,
                    "isCooldownActive" to cooldownActive,
                    "cooldownRemainingMillis" to cooldownRemainingMillis,
                    "lastSessionDurationMillis" to prefs.getLastSessionDurationMillis()
                )
                result.success(state)
            }
            "getTodos" -> {
                try {
                    val repo = TodoRepository(activity)
                    val todos = repo.getAll()
                    result.success(todos.map { it.toMap() })
                } catch (e: TodoException) {
                    result.error(e.code, e.message, null)
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            "addTodo" -> {
                try {
                    val title = call.argument<String>("title") ?: ""
                    val priority = call.argument<Int>("priority") ?: -1
                    val dueAtMillis = call.argument<Number>("dueAtMillis")?.toLong()
                    val description = call.argument<String>("description")
                    val repo = TodoRepository(activity)
                    val todo = repo.add(title, priority, dueAtMillis, description)
                    TodoScheduler.schedule(activity, todo)
                    result.success(todo.toMap())
                } catch (e: TodoException) {
                    result.error(e.code, e.message, null)
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            "updateTodo" -> {
                try {
                    val id = call.argument<String>("id")
                    if (id == null) {
                        result.error("NOT_FOUND", "Missing id", null)
                        return
                    }
                    val title = call.argument<String>("title") ?: ""
                    val priority = call.argument<Int>("priority") ?: -1
                    val dueAtMillis = call.argument<Number>("dueAtMillis")?.toLong()
                    val hasDescription = call.hasArgument("description")
                    val description = if (hasDescription) call.argument<String>("description") else null
                    val repo = TodoRepository(activity)
                    val todo = repo.update(id, title, priority, dueAtMillis, description, hasDescription)
                    TodoScheduler.cancel(activity, todo.id)
                    TodoScheduler.schedule(activity, todo)
                    result.success(todo.toMap())
                } catch (e: TodoException) {
                    result.error(e.code, e.message, null)
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            "deleteTodo" -> {
                try {
                    val id = call.argument<String>("id")
                    if (id == null) {
                        result.error("NOT_FOUND", "Missing id", null)
                        return
                    }
                    val repo = TodoRepository(activity)
                    repo.delete(id)
                    TodoScheduler.cancel(activity, id)
                    TodoScheduler.cancelNotification(activity, id)
                    result.success(true)
                } catch (e: TodoException) {
                    result.error(e.code, e.message, null)
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            "setTodoDone" -> {
                try {
                    val id = call.argument<String>("id")
                    if (id == null) {
                        result.error("NOT_FOUND", "Missing id", null)
                        return
                    }
                    val done = call.argument<Boolean>("done") ?: false
                    val repo = TodoRepository(activity)
                    val todo = repo.setDone(id, done)
                    if (done) {
                        TodoScheduler.cancel(activity, todo.id)
                        TodoScheduler.cancelNotification(activity, todo.id)
                    } else {
                        TodoScheduler.schedule(activity, todo)
                    }
                    result.success(todo.toMap())
                } catch (e: TodoException) {
                    result.error(e.code, e.message, null)
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            "clearDoneTodos" -> {
                try {
                    val repo = TodoRepository(activity)
                    val removedIds = repo.clearDone()
                    for (id in removedIds) {
                        TodoScheduler.cancel(activity, id)
                        TodoScheduler.cancelNotification(activity, id)
                    }
                    result.success(removedIds.size)
                } catch (e: TodoException) {
                    result.error(e.code, e.message, null)
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            "getLaunchTodoId" -> {
                result.success(MainActivity.consumeLaunchTodoId())
            }
            "getDailyStats" -> {
                try {
                    val days = call.argument<Int>("days") ?: 7
                    if (days !in 1..30) {
                        result.error("INVALID_ARGS", "days must be between 1 and 30", null)
                        return
                    }
                    val stats = StatsRepository(activity.applicationContext).getRecent(days)
                    result.success(stats.map { it.toMap() })
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            "getPauseEnabled" -> {
                try {
                    result.success(SettingsRepository(activity.applicationContext).isPauseEnabled())
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            "setPauseEnabled" -> {
                try {
                    val enabled = call.argument<Boolean>("enabled")
                    if (enabled == null) {
                        result.error("INVALID_ARGS", "Missing 'enabled' argument", null)
                        return
                    }
                    SettingsRepository(activity.applicationContext).setPauseEnabled(enabled)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            "isCountingEnabled" -> {
                try {
                    result.success(PermissionManager.isAccessibilityEnabled(activity.applicationContext))
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            "openAccessibilitySettings" -> {
                try {
                    val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    activity.startActivity(intent)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("INTERNAL", "Failed to open accessibility settings", null)
                }
            }
            "getLimitSettings" -> {
                try {
                    val settings = LimitsRepository(activity.applicationContext).getSettings()
                    result.success(settings.toMap())
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            "setLimitSettings" -> {
                try {
                    val args = call.arguments as? Map<*, *>
                    if (args == null) {
                        result.error("INVALID_ARGS", "Expected settings map", null)
                        return
                    }
                    val parsed = LimitSettings.fromMap(args)
                    LimitsRepository(activity.applicationContext).saveSettings(parsed)
                    result.success(null)
                } catch (e: IllegalArgumentException) {
                    result.error("INVALID_ARGS", e.message, null)
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            "getInsights" -> {
                try {
                    val appContext = activity.applicationContext
                    val recentDays = StatsRepository(appContext).getRecent(StatsLogic.RETENTION_DAYS)
                    val settings = LimitsRepository(appContext).getSettings()
                    val summary = InsightsLogic.compute(recentDays, settings, StatsLogic.todayKey())
                    result.success(summary.toMap())
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun isServiceRunning(context: Context, serviceClass: Class<*>): Boolean {
        val manager = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        @Suppress("DEPRECATION")
        for (service in manager.getRunningServices(Int.MAX_VALUE)) {
            if (serviceClass.name == service.service.className) return true
        }
        return false
    }
}
