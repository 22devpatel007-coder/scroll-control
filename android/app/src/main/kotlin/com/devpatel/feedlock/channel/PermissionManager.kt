package com.devpatel.feedlock.channel

import android.app.Activity
import android.app.AlarmManager
import android.app.AppOpsManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.devpatel.feedlock.service.InstagramAccessibilityService

/**
 * Central authority for checking/requesting permissions.
 * No permission state is cached here — always queries the OS directly so
 * revocation is caught on the very next check (required for fail-closed behavior).
 */
object PermissionManager {

    const val TYPE_USAGE_ACCESS = "usage_access"
    const val TYPE_OVERLAY = "overlay"
    const val TYPE_BATTERY_OPTIMIZATION = "battery_optimization"
    const val TYPE_NOTIFICATIONS = "notifications"
    const val TYPE_EXACT_ALARM = "exact_alarm"

    private const val NOTIFICATION_REQUEST_CODE = 1001

    fun isGranted(context: Context, type: String): Boolean = when (type) {
        TYPE_USAGE_ACCESS -> hasUsageAccess(context)
        TYPE_OVERLAY -> Settings.canDrawOverlays(context)
        TYPE_BATTERY_OPTIMIZATION -> isIgnoringBatteryOptimizations(context)
        TYPE_NOTIFICATIONS -> hasNotificationPermission(context)
        TYPE_EXACT_ALARM -> hasExactAlarmPermission(context)
        else -> false
    }

    /** All four required permissions currently granted. (exact_alarm is optional and excluded). */
    fun allGranted(context: Context): Boolean =
        hasUsageAccess(context) &&
            Settings.canDrawOverlays(context) &&
            isIgnoringBatteryOptimizations(context) &&
            hasNotificationPermission(context)

    /**
     * Returns whether Feedlock's optional Instagram counting accessibility service is enabled.
     * Deliberately excluded from [allGranted] so monitoring never depends on it.
     */
    fun isAccessibilityEnabled(context: Context): Boolean {
        return try {
            val enabled = Settings.Secure.getInt(
                context.contentResolver,
                Settings.Secure.ACCESSIBILITY_ENABLED,
                0
            )
            if (enabled != 1) return false

            val enabledServices = Settings.Secure.getString(
                context.contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            ) ?: return false

            val expected = ComponentName(context, InstagramAccessibilityService::class.java)
            val expectedFlat = expected.flattenToString()
            enabledServices.split(':').any { entry ->
                entry.equals(expectedFlat, ignoreCase = true) ||
                    ComponentName.unflattenFromString(entry) == expected
            }
        } catch (_: Exception) {
            false
        }
    }

    /** Opens the correct settings screen/dialog for the given permission type. */
    fun request(activity: Activity, type: String) {
        when (type) {
            TYPE_USAGE_ACCESS -> {
                val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                    data = Uri.parse("package:${activity.packageName}")
                }
                activity.startActivity(intent)
            }
            TYPE_OVERLAY -> {
                val intent = Intent(
                    Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                    Uri.parse("package:${activity.packageName}")
                )
                activity.startActivity(intent)
            }
            TYPE_BATTERY_OPTIMIZATION -> {
                val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                    data = Uri.parse("package:${activity.packageName}")
                }
                activity.startActivity(intent)
            }
            TYPE_NOTIFICATIONS -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    ActivityCompat.requestPermissions(
                        activity,
                        arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),
                        NOTIFICATION_REQUEST_CODE
                    )
                }
                // Pre-33: notification permission is granted at install, nothing to request.
            }
            TYPE_EXACT_ALARM -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val intent = Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                        data = Uri.parse("package:${activity.packageName}")
                    }
                    activity.startActivity(intent)
                }
            }
        }
    }

    private fun hasExactAlarmPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        return alarmManager?.canScheduleExactAlarms() ?: false
    }

    private fun hasUsageAccess(context: Context): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = appOps.unsafeCheckOpNoThrow(
            AppOpsManager.OPSTR_GET_USAGE_STATS,
            android.os.Process.myUid(),
            context.packageName
        )
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun isIgnoringBatteryOptimizations(context: Context): Boolean {
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(context.packageName)
    }

    private fun hasNotificationPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return ContextCompat.checkSelfPermission(
            context,
            android.Manifest.permission.POST_NOTIFICATIONS
        ) == android.content.pm.PackageManager.PERMISSION_GRANTED
    }
}
