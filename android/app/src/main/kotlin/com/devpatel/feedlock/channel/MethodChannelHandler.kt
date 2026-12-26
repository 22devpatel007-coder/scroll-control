package com.devpatel.feedlock.channel

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.app.Activity
import androidx.core.content.ContextCompat
import com.devpatel.feedlock.MainActivity
import com.devpatel.feedlock.data.InsightsLogic
import com.devpatel.feedlock.data.LimitSettings
import com.devpatel.feedlock.data.LimitsRepository
import com.devpatel.feedlock.data.PrefsRepository
import com.devpatel.feedlock.data.ProjectException
import com.devpatel.feedlock.data.ProjectLogic
import com.devpatel.feedlock.data.ProjectRepository
import com.devpatel.feedlock.data.ProjectStepInput
import com.devpatel.feedlock.data.SettingsRepository
import com.devpatel.feedlock.data.ShareCardRepository
import com.devpatel.feedlock.data.SharePeriod
import com.devpatel.feedlock.data.StatsLogic
import com.devpatel.feedlock.data.StatsRepository
import com.devpatel.feedlock.data.TodoException
import com.devpatel.feedlock.data.TodoRepository
import com.devpatel.feedlock.ideas.IdeaException
import com.devpatel.feedlock.ideas.IdeaNotifier
import com.devpatel.feedlock.ideas.IdeaScheduler
import com.devpatel.feedlock.ideas.IdeaSettingsData
import com.devpatel.feedlock.ideas.IdeaSettingsRepository
import com.devpatel.feedlock.reminder.TodoScheduler
import com.devpatel.feedlock.service.MonitorForegroundService
import com.devpatel.feedlock.service.WatchdogWorker
import com.devpatel.feedlock.share.ImageSharer
import com.devpatel.feedlock.share.ShareImageException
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
            "isNotificationEnabled" -> {
                result.success(PermissionManager.areNotificationsEnabled(activity.applicationContext))
            }
            "openNotificationSettings" -> {
                try {
                    PermissionManager.openNotificationSettings(activity)
                    result.success(null)
                } catch (e: Exception) {
                    result.error("INTERNAL", "Failed to open notification settings", null)
                }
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
                    val recordedDays = StatsRepository(appContext).getRecorded()
                    val settings = LimitsRepository(appContext).getSettings()
                    val summary = InsightsLogic.compute(recordedDays, settings, StatsLogic.todayKey())
                    result.success(summary.toMap())
                } catch (e: Exception) {
                    result.error("INTERNAL", "Internal error", null)
                }
            }
            "getProjects" -> {
                try {
                    val todos = TodoRepository(activity).getAll()
                    val doneIds = todos.filter { it.done }.map { it.id }.toSet()
                    val existingIds = todos.map { it.id }.toSet()
                    val pendingIds = todos.filter { !it.done }.map { it.id }.toSet()
                    val projectRepo = ProjectRepository(activity)
                    val data = projectRepo.applyTaskState(doneIds, existingIds)
                    val sorted = ProjectLogic.sortProjects(data.projects, data.activeId)
                    result.success(data.copy(projects = sorted).toMap(pendingIds))
                } catch (e: Exception) {
                    handleProjectError(result, e)
                }
            }
            "saveProject" -> {
                try {
                    val id = when (val rawId = call.argument<Any>("id")) {
                        null -> null
                        is String -> rawId
                        else -> throw ProjectException("INVALID_ARG", "Invalid project id.")
                    }
                    val title = when (val rawTitle = call.argument<Any>("title")) {
                        null -> ""
                        is String -> rawTitle
                        else -> throw ProjectException("INVALID_ARG", "Invalid project title.")
                    }
                    val understanding = when (val rawUnderstanding = call.argument<Any>("understanding")) {
                        null -> ""
                        is String -> rawUnderstanding
                        else -> throw ProjectException("INVALID_ARG", "Invalid project understanding.")
                    }
                    val status = when (val rawStatus = call.argument<Any>("status")) {
                        null -> -1
                        is Int -> rawStatus
                        else -> throw ProjectException("INVALID_ARG", "Invalid project status.")
                    }
                    val stepInputs = if (call.hasArgument("steps")) {
                        val rawSteps = call.argument<Any>("steps")
                        if (rawSteps == null) {
                            emptyList()
                        } else if (rawSteps is List<*>) {
                            rawSteps.map { entry ->
                                val map = entry as? Map<*, *>
                                    ?: throw ProjectException("INVALID_ARG", "Invalid step entry.")
                                val stepId = map["id"]?.let {
                                    it as? String ?: throw ProjectException("INVALID_ARG", "Invalid step id.")
                                }
                                val stepText = when (val rawText = map["text"]) {
                                    null -> ""
                                    is String -> rawText
                                    else -> throw ProjectException("INVALID_ARG", "Invalid step text.")
                                }
                                val stepDone = when (val rawDone = map["done"]) {
                                    null -> false
                                    is Boolean -> rawDone
                                    else -> throw ProjectException("INVALID_ARG", "Invalid step status.")
                                }
                                ProjectStepInput(id = stepId, text = stepText, done = stepDone)
                            }
                        } else {
                            throw ProjectException("INVALID_ARG", "Steps must be a list.")
                        }
                    } else {
                        emptyList()
                    }
                    val projectRepo = ProjectRepository(activity)
                    val project = projectRepo.save(id, title, understanding, status, stepInputs)
                    val pendingIds = TodoRepository(activity).getAll()
                        .filter { !it.done }
                        .map { it.id }
                        .toSet()
                    result.success(project.toMap(pendingIds))
                } catch (e: Exception) {
                    handleProjectError(result, e)
                }
            }
            "deleteProject" -> {
                try {
                    val id = call.argument<String>("id")
                    if (id.isNullOrBlank()) {
                        result.error("INVALID_ARG", "Missing project id.", null)
                        return
                    }
                    result.success(ProjectRepository(activity).delete(id))
                } catch (e: Exception) {
                    handleProjectError(result, e)
                }
            }
            "setActiveProject" -> {
                try {
                    val id = when (val rawId = call.argument<Any>("id")) {
                        null -> null
                        is String -> rawId
                        else -> throw ProjectException("INVALID_ARG", "Invalid project id.")
                    }
                    result.success(ProjectRepository(activity).setActive(id))
                } catch (e: Exception) {
                    handleProjectError(result, e)
                }
            }
            "setProjectStepDone" -> {
                try {
                    val projectId = call.argument<String>("projectId")
                    val stepId = call.argument<String>("stepId")
                    val done = call.argument<Boolean>("done")
                    if (projectId.isNullOrBlank() || stepId.isNullOrBlank() || done == null) {
                        result.error("INVALID_ARG", "Missing step update arguments.", null)
                        return
                    }
                    val projectRepo = ProjectRepository(activity)
                    val todoRepo = TodoRepository(activity)
                    val updated = projectRepo.setStepDone(projectId, stepId, done)
                    if (done) {
                        val step = updated.steps.find { it.id == stepId }
                        val taskId = step?.taskId
                        if (taskId != null) {
                            val todo = todoRepo.getById(taskId)
                            if (todo != null && !todo.done) {
                                todoRepo.setDone(todo.id, true)
                                TodoScheduler.cancel(activity, todo.id)
                                TodoScheduler.cancelNotification(activity, todo.id)
                            }
                        }
                    }
                    val pendingIds = todoRepo.getAll()
                        .filter { !it.done }
                        .map { it.id }
                        .toSet()
                    result.success(updated.toMap(pendingIds))
                } catch (e: Exception) {
                    handleProjectError(result, e)
                }
            }
            "addNextStepToTasks" -> {
                try {
                    val projectId = call.argument<String>("projectId")
                    if (projectId.isNullOrBlank()) {
                        result.error("INVALID_ARG", "Missing project id.", null)
                        return
                    }
                    val todoRepo = TodoRepository(activity)
                    val projectRepo = ProjectRepository(activity)
                    val todos = todoRepo.getAll()
                    val doneIds = todos.filter { it.done }.map { it.id }.toSet()
                    val existingIds = todos.map { it.id }.toSet()
                    val pendingIds = todos.filter { !it.done }.map { it.id }.toSet()
                    val data = projectRepo.applyTaskState(doneIds, existingIds)
                    val project = data.projects.find { it.id == projectId }
                        ?: throw ProjectException("NOT_FOUND", "Project not found.")
                    if (data.activeId != projectId) {
                        throw ProjectException("INVALID_ARG", "Only the active project can add its next step.")
                    }
                    val next = ProjectLogic.nextStep(project)
                    if (next == null || (next.taskId != null && next.taskId in pendingIds)) {
                        result.success(mapOf("added" to false))
                        return
                    }
                    val todo = todoRepo.add(next.text, 0, null, null)
                    TodoScheduler.schedule(activity, todo)
                    projectRepo.linkTask(projectId, next.id, todo.id)
                    result.success(mapOf("added" to true))
                } catch (e: Exception) {
                    handleProjectError(result, e)
                }
            }
            "getIdeaSettings" -> {
                try {
                    val appContext = activity.applicationContext
                    val settings = IdeaSettingsRepository(appContext).load()
                    result.success(ideaSettingsToMap(appContext, settings))
                } catch (e: IdeaException) {
                    result.error(e.code, e.message, null)
                } catch (e: Exception) {
                    result.error("STORAGE", "Couldn't read saved idea settings.", null)
                }
            }
            "saveIdeaSettings" -> {
                try {
                    val rawCaptureEnabled = call.argument<Any>("captureEnabled")
                    if (rawCaptureEnabled !is Boolean) {
                        throw IdeaException("INVALID_ARG", "Invalid capture setting.")
                    }
                    val rawRemindersEnabled = call.argument<Any>("remindersEnabled")
                    if (rawRemindersEnabled !is Boolean) {
                        throw IdeaException("INVALID_ARG", "Invalid reminder setting.")
                    }
                    val rawTimes = call.argument<Any>("times")
                    if (rawTimes !is List<*>) {
                        throw IdeaException("INVALID_ARG", "Reminder times must be a list.")
                    }
                    val times = rawTimes.map { entry ->
                        when (entry) {
                            is Int -> entry
                            else -> throw IdeaException("INVALID_ARG", "Invalid reminder time.")
                        }
                    }
                    val appContext = activity.applicationContext
                    val saved = IdeaSettingsRepository(appContext).saveSettings(
                        rawCaptureEnabled,
                        rawRemindersEnabled,
                        times
                    )
                    if (saved.captureEnabled) {
                        IdeaNotifier.showCapture(appContext)
                    } else {
                        IdeaNotifier.cancelCapture(appContext)
                    }
                    if (saved.remindersEnabled) {
                        IdeaScheduler.scheduleAll(appContext)
                    } else {
                        IdeaScheduler.cancelAll(appContext)
                    }
                    result.success(ideaSettingsToMap(appContext, saved))
                } catch (e: IdeaException) {
                    result.error(e.code, e.message, null)
                } catch (e: Exception) {
                    result.error("STORAGE", "Couldn't save idea settings.", null)
                }
            }
            "sendTestIdeaNotification" -> {
                try {
                    val sent = IdeaNotifier.showTest(activity.applicationContext)
                    result.success(sent)
                } catch (e: Exception) {
                    result.error("STORAGE", "Couldn't send test notification.", null)
                }
            }
            "consumeLaunchIdea" -> {
                result.success(MainActivity.consumeLaunchIdeaId())
            }
            "getShareCard" -> {
                try {
                    val rawPeriod = call.argument<Any>("period")
                    val period = if (rawPeriod is String) {
                        SharePeriod.fromWire(rawPeriod)
                    } else {
                        null
                    }
                    if (period == null) {
                        result.error("INVALID_ARG", "Invalid share period.", null)
                        return
                    }
                    val data = ShareCardRepository(activity.applicationContext).getShareCard(period)
                    result.success(data.toMap())
                } catch (e: Exception) {
                    result.error("STORAGE", "Couldn't load share card.", null)
                }
            }
            "shareImage" -> {
                try {
                    val bytes = call.argument<ByteArray>("bytes")
                    ImageSharer.sharePng(activity, bytes)
                    result.success(true)
                } catch (e: ShareImageException) {
                    result.error(e.code, e.message, null)
                } catch (e: Exception) {
                    result.error("SHARE_FAILED", "Couldn't share image.", null)
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun ideaSettingsToMap(
        appContext: Context,
        settings: IdeaSettingsData
    ): Map<String, Any?> {
        return mapOf(
            "captureEnabled" to settings.captureEnabled,
            "remindersEnabled" to settings.remindersEnabled,
            "times" to settings.times,
            "notificationsAllowed" to IdeaNotifier.areNotificationsAllowed(appContext),
            "nextReminderAt" to IdeaScheduler.nextReminderAtMillis(settings)
        )
    }

    private fun handleProjectError(result: MethodChannel.Result, e: Exception) {
        when (e) {
            is ProjectException -> result.error(e.code, e.message, null)
            is TodoException -> when (e.code) {
                "LIMIT_REACHED" -> result.error("LIMIT", "Task limit reached.", null)
                "NOT_FOUND" -> result.error("NOT_FOUND", "Task not found.", null)
                else -> result.error("INVALID_ARG", "Couldn't update task for this step.", null)
            }
            else -> result.error("STORAGE", "Couldn't update projects.", null)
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
