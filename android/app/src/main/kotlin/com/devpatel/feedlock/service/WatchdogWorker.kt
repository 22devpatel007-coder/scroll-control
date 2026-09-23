package com.devpatel.feedlock.service

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import java.util.concurrent.TimeUnit

/**
 * Periodic WorkManager job (~15 min, Android's minimum interval) that
 * restarts MonitorForegroundService if it's not running. Second layer of
 * resilience on top of START_STICKY (FR-012).
 */
class WatchdogWorker(
    context: Context,
    params: WorkerParameters
) : CoroutineWorker(context, params) {

    override suspend fun doWork(): Result {
        val appContext = applicationContext
        if (!isServiceRunning(appContext, MonitorForegroundService::class.java)) {
            val serviceIntent = Intent(appContext, MonitorForegroundService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                appContext.startForegroundService(serviceIntent)
            } else {
                appContext.startService(serviceIntent)
            }
        }
        return Result.success()
    }

    private fun isServiceRunning(context: Context, serviceClass: Class<*>): Boolean {
        val manager = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        @Suppress("DEPRECATION")
        val runningServices = manager.getRunningServices(Int.MAX_VALUE)
        return runningServices.any { it.service.className == serviceClass.name }
    }

    companion object {
        private const val WORK_NAME = "feedlock_watchdog"
        private const val INTERVAL_MINUTES = 15L // Android's enforced minimum for periodic work

        /** Call once, e.g. from MainActivity/Application.onCreate, to schedule the watchdog. */
        fun schedule(context: Context) {
            val request = PeriodicWorkRequestBuilder<WatchdogWorker>(
                INTERVAL_MINUTES, TimeUnit.MINUTES
            ).build()

            WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                WORK_NAME,
                ExistingPeriodicWorkPolicy.KEEP,
                request
            )
        }
        /** Call to stop the watchdog, e.g. when the user manually stops monitoring. */
fun cancel(context: Context) {
    WorkManager.getInstance(context).cancelUniqueWork(WORK_NAME)
}
    }
}