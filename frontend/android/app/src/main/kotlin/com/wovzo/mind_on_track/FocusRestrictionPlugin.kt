package com.wovzo.mind_on_track

import android.app.AppOpsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.os.Process
import android.provider.Settings
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class FocusRestrictionPlugin(private val context: Context) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "com.wovzo.mind_on_track/focus_restrictions"
        const val PREFS_NAME = "mot_focus_restrictions_native"
        const val KEY_ACTIVE = "is_active"
        const val KEY_PAUSED = "is_paused"
        const val KEY_SESSION_ID = "session_id"
        const val KEY_BLOCKED = "blocked_packages"
        const val KEY_ALLOWED = "allowed_packages"
        const val KEY_STRICT = "strict_mode"

        private val ESSENTIAL_PACKAGES = setOf(
            "com.wovzo.mind_on_track",
            "com.android.dialer",
            "com.google.android.dialer",
            "com.samsung.android.dialer",
            "com.android.emergency",
            "com.android.phone",
            "com.android.settings",
            "com.android.systemui",
            "com.android.contacts",
            "com.google.android.contacts",
            "com.android.server.telecom"
        )

        fun registerWith(flutterEngine: FlutterEngine, context: Context) {
            val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            channel.setMethodCallHandler(FocusRestrictionPlugin(context))
        }

        fun hasUsageAccess(context: Context): Boolean {
            return try {
                val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
                val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    appOps.unsafeCheckOpNoThrow(
                        AppOpsManager.OPSTR_GET_USAGE_STATS,
                        Process.myUid(),
                        context.packageName
                    )
                } else {
                    @Suppress("DEPRECATION")
                    appOps.checkOpNoThrow(
                        AppOpsManager.OPSTR_GET_USAGE_STATS,
                        Process.myUid(),
                        context.packageName
                    )
                }
                mode == AppOpsManager.MODE_ALLOWED
            } catch (_: Exception) {
                false
            }
        }

        fun hasOverlayPermission(context: Context): Boolean {
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                Settings.canDrawOverlays(context)
            } else {
                true
            }
        }

        fun isEssentialPackage(packageName: String): Boolean {
            val lower = packageName.lowercase()
            if (ESSENTIAL_PACKAGES.contains(lower)) return true
            return lower.contains("dialer") ||
                lower.contains("emergency") ||
                lower.contains("telecom")
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getCapabilities" -> result.success(buildCapabilitiesMap())
            "getInstalledApps" -> result.success(queryLaunchableApps())
            "requestPermissions" -> result.success(requestMissingPermission())
            "openPermissionSettings" -> {
                openSettingsScreen()
                result.success(null)
            }
            "startRestrictions" -> result.success(handleStartRestrictions(call))
            "pauseRestrictions" -> result.success(handlePauseRestrictions())
            "resumeRestrictions" -> result.success(handleResumeRestrictions(call))
            "stopRestrictions" -> {
                stopMonitorAndClearPrefs()
                result.success(null)
            }
            "getStatus" -> result.success(buildCurrentStatusMap())
            "recoverStaleState" -> {
                stopMonitorAndClearPrefs()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun buildCapabilitiesMap(): Map<String, Any> {
        val usageOk = hasUsageAccess(context)
        val overlayOk = hasOverlayPermission(context)
        val missing = mutableListOf<String>()
        if (!usageOk) missing.add("Usage Access (PACKAGE_USAGE_STATS)")
        if (!overlayOk) missing.add("Display over other apps (SYSTEM_ALERT_WINDOW)")

        val ready = usageOk && overlayOk
        return mapOf(
            "status" to if (ready) "supportedWithLimitations" else "permissionRequired",
            "canDiscoverApps" to true,
            "canBlockApps" to ready,
            "hasUsageAccessPermission" to usageOk,
            "hasOverlayPermission" to overlayOk,
            "requiredPermissions" to missing,
            "explanation" to if (ready) {
                "Android UsageStats monitoring and blocking screen are ready. Note: Uses foreground polling (~1s) rather than an OS kernel lock; subject to OEM battery policies."
            } else {
                "Grant ${missing.joinToString(" and ")} so MOT can detect when a restricted app is opened during a focus session."
            }
        )
    }

    private fun queryLaunchableApps(): List<Map<String, Any?>> {
        val pm = context.packageManager
        val intent = Intent(Intent.ACTION_MAIN, null).apply {
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        val resolved = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(intent, 0)
        }

        val seen = HashSet<String>()
        val list = mutableListOf<Map<String, Any?>>()
        for (ri in resolved) {
            val pkg = ri.activityInfo?.packageName ?: continue
            if (!seen.add(pkg)) continue
            if (pkg == context.packageName) continue

            val appInfo = ri.activityInfo.applicationInfo
            val isSystem = (appInfo.flags and ApplicationInfo.FLAG_SYSTEM) != 0
            val essential = isEssentialPackage(pkg)
            val label = ri.loadLabel(pm)?.toString() ?: pkg
            val iconBytes = try {
                drawableToPngBytes(ri.loadIcon(pm))
            } catch (_: Exception) {
                null
            }
            list.add(
                mapOf(
                    "packageName" to pkg,
                    "appName" to label,
                    "isSystemApp" to isSystem,
                    "isEssential" to essential,
                    "iconBytes" to iconBytes
                )
            )
        }
        return list
    }

    private fun drawableToPngBytes(drawable: Drawable): ByteArray? {
        val bitmap = if (drawable is BitmapDrawable && drawable.bitmap != null) {
            Bitmap.createScaledBitmap(drawable.bitmap, 48, 48, true)
        } else {
            val b = Bitmap.createBitmap(48, 48, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(b)
            drawable.setBounds(0, 0, canvas.width, canvas.height)
            drawable.draw(canvas)
            b
        }
        val stream = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.PNG, 90, stream)
        return stream.toByteArray()
    }

    private fun requestMissingPermission(): Boolean {
        if (!hasUsageAccess(context)) {
            val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            return false
        }
        if (!hasOverlayPermission(context) && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val intent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:${context.packageName}")
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
            return false
        }
        return true
    }

    private fun openSettingsScreen() {
        requestMissingPermission()
    }

    private fun handleStartRestrictions(call: MethodCall): Map<String, Any> {
        if (!hasUsageAccess(context) || !hasOverlayPermission(context)) {
            return mapOf(
                "status" to "permissionDenied",
                "isEnforced" to false,
                "message" to "Usage Access or Overlay permission is missing. Timer runs without app blocking."
            )
        }
        val sessionId = call.argument<String>("sessionId") ?: ""
        val blocked = call.argument<List<String>>("blockedAppIds") ?: emptyList()
        val allowed = call.argument<List<String>>("allowedAppIds") ?: emptyList()
        val strictMode = call.argument<Boolean>("strictMode") ?: false

        val filteredBlocked = blocked.filterNot { isEssentialPackage(it) }.toSet()
        if (filteredBlocked.isEmpty()) {
            return mapOf(
                "status" to "inactive",
                "isEnforced" to false,
                "message" to "No blockable applications selected."
            )
        }

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean(KEY_ACTIVE, true)
            .putBoolean(KEY_PAUSED, false)
            .putString(KEY_SESSION_ID, sessionId)
            .putStringSet(KEY_BLOCKED, filteredBlocked)
            .putStringSet(KEY_ALLOWED, allowed.toSet())
            .putBoolean(KEY_STRICT, strictMode)
            .apply()

        val serviceIntent = Intent(context, AppUsageMonitorService::class.java)
        ContextCompat.startForegroundService(context, serviceIntent)

        return mapOf(
            "status" to "active",
            "isEnforced" to true,
            "message" to "Foreground usage monitor active (${filteredBlocked.size} blocked app(s))."
        )
    }

    private fun handlePauseRestrictions(): Map<String, Any> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().putBoolean(KEY_PAUSED, true).apply()
        context.stopService(Intent(context, AppUsageMonitorService::class.java))
        return mapOf(
            "status" to "paused",
            "isEnforced" to false,
            "message" to "Session paused; foreground monitor stopped and restrictions released."
        )
    }

    private fun handleResumeRestrictions(call: MethodCall): Map<String, Any> {
        return handleStartRestrictions(call)
    }

    private fun stopMonitorAndClearPrefs() {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit().clear().apply()
        context.stopService(Intent(context, AppUsageMonitorService::class.java))
    }

    private fun buildCurrentStatusMap(): Map<String, Any> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val active = prefs.getBoolean(KEY_ACTIVE, false)
        val paused = prefs.getBoolean(KEY_PAUSED, false)
        val permsOk = hasUsageAccess(context) && hasOverlayPermission(context)
        val status = when {
            !permsOk -> "permissionDenied"
            !active -> "inactive"
            paused -> "paused"
            else -> "active"
        }
        return mapOf(
            "status" to status,
            "isEnforced" to (status == "active" && AppUsageMonitorService.isRunning),
            "sessionId" to (prefs.getString(KEY_SESSION_ID, "") ?: "")
        )
    }
}
