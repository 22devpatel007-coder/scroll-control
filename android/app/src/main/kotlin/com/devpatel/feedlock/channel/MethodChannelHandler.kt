package com.devpatel.feedlock.channel

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.app.Activity
import androidx.core.content.ContextCompat
import com.devpatel.feedlock.data.PrefsRepository
import com.devpatel.feedlock.service.MonitorForegroundService
import com.devpatel.feedlock.service.WatchdogWorker
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import android.os.SystemClock

/**
 * Single MethodChannel entry point: com.devpatel.feedlock/monitor
 * Handles permission checks and monitoring/dashboard calls from Flutter.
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