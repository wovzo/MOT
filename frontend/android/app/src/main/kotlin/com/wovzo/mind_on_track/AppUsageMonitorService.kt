package com.wovzo.mind_on_track

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import androidx.core.app.NotificationCompat

class AppUsageMonitorService : Service() {

    companion object {
        const val CHANNEL_ID = "mot_focus_monitor"
        const val NOTIFICATION_ID = 8001
        @Volatile
        var isRunning: Boolean = false
    }

    private val handler = Handler(Looper.getMainLooper())
    private var lastBlockedLaunchMs = 0L

    private val pollRunnable = object : Runnable {
        override fun run() {
            checkForegroundApp()
            handler.postDelayed(this, 1000L)
        }
    }

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, buildNotification())
        handler.post(pollRunnable)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        handler.removeCallbacks(pollRunnable)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun checkForegroundApp() {
        val prefs = getSharedPreferences(FocusRestrictionPlugin.PREFS_NAME, Context.MODE_PRIVATE)
        val isActive = prefs.getBoolean(FocusRestrictionPlugin.KEY_ACTIVE, false)
        val isPaused = prefs.getBoolean(FocusRestrictionPlugin.KEY_PAUSED, false)
        if (!isActive || isPaused) {
            stopSelf()
            return
        }

        if (!FocusRestrictionPlugin.hasUsageAccess(this) ||
            !FocusRestrictionPlugin.hasOverlayPermission(this)
        ) {
            prefs.edit().putBoolean(FocusRestrictionPlugin.KEY_ACTIVE, false).apply()
            stopSelf()
            return
        }

        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        if (!pm.isInteractive) return

        val blocked = prefs.getStringSet(FocusRestrictionPlugin.KEY_BLOCKED, emptySet()) ?: emptySet()
        val allowed = prefs.getStringSet(FocusRestrictionPlugin.KEY_ALLOWED, emptySet()) ?: emptySet()
        if (blocked.isEmpty()) return

        val foregroundPkg = detectCurrentForegroundPackage() ?: return
        if (foregroundPkg == packageName ||
            FocusRestrictionPlugin.isEssentialPackage(foregroundPkg) ||
            allowed.contains(foregroundPkg)
        ) {
            return
        }

        if (blocked.contains(foregroundPkg)) {
            val now = System.currentTimeMillis()
            if (now - lastBlockedLaunchMs > 1200L) {
                lastBlockedLaunchMs = now
                val blockIntent = Intent(this, FocusBlockActivity::class.java).apply {
                    addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_CLEAR_TOP or
                            Intent.FLAG_ACTIVITY_SINGLE_TOP
                    )
                    putExtra("blocked_package", foregroundPkg)
                }
                startActivity(blockIntent)
            }
        }
    }

    private fun detectCurrentForegroundPackage(): String? {
        val usm = getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return null
        val end = System.currentTimeMillis()
        val start = end - 5000L
        val events = usm.queryEvents(start, end)
        val event = UsageEvents.Event()
        var latestPkg: String? = null
        var latestTs = 0L
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val isResume = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                event.eventType == UsageEvents.Event.ACTIVITY_RESUMED
            } else {
                @Suppress("DEPRECATION")
                event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND
            }
            if (isResume && event.timeStamp >= latestTs) {
                latestTs = event.timeStamp
                latestPkg = event.packageName
            }
        }
        return latestPkg
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Focus Mode Monitor",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Active while a Mind On Track focus session is restricting selected apps."
            }
            val nm = getSystemService(NotificationManager::class.java)
            nm.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("Focus Mode Active")
            .setContentText("Mind On Track is monitoring restricted applications.")
            .setSmallIcon(R.mipmap.launcher_icon)
            .setOngoing(true)
            .setContentIntent(pendingIntent)
            .build()
    }
}
