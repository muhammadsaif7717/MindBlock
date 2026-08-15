package com.mindlock.app

import android.content.Context
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.util.Log
import android.provider.Settings
import android.content.Intent
import android.text.TextUtils
import android.app.AppOpsManager
import android.os.Process
import android.content.ComponentName

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.mindlock.app/blocker"

    override fun onResume() {
        super.onResume()
        val prefs = getSharedPreferences("MindLockPrefs", Context.MODE_PRIVATE)
        val focusEndTimeMillis = prefs.getLong("focus_end_time_millis", 0L)
        
        if (System.currentTimeMillis() < focusEndTimeMillis) {
            try {
                startLockTask()
            } catch (e: Exception) {
                Log.e("MainActivity", "Failed to start Lock Task: ${e.message}")
            }
        } else {
            try {
                stopLockTask()
            } catch (e: Exception) {
                // Ignore
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "updateBlockedApps") {
                val enabled = call.argument<Boolean>("enabled") ?: false
                val blockedApps = call.argument<String>("blockedApps") ?: ""
                val prefs = getSharedPreferences("MindLockPrefs", Context.MODE_PRIVATE)
                prefs.edit()
                    .putBoolean("block_mode_enabled", enabled)
                    .putString("blocked_apps", blockedApps)
                    .apply()
                result.success(true)
            } else if (call.method == "getInitialRouteInfo") {
                val isBlockedApp = intent.getBooleanExtra("isBlockedApp", false)
                val isReelsBlock = intent.getBooleanExtra("isReelsBlock", false)
                val blockedPackageName = intent.getStringExtra("blockedPackageName") ?: ""
                
                // Clear the intent extras so it doesn't trigger again on hot restart
                intent.removeExtra("isBlockedApp")
                intent.removeExtra("isReelsBlock")
                intent.removeExtra("blockedPackageName")
                
                result.success(mapOf(
                    "isBlockedApp" to isBlockedApp,
                    "isReelsBlock" to isReelsBlock,
                    "blockedPackageName" to blockedPackageName
                ))
            } else if (call.method == "setFocusEndTime") {
                val arg = call.argument<Any>("endTimeMillis")
                val endTimeMillis = when (arg) {
                    is Int -> arg.toLong()
                    is Long -> arg
                    else -> 0L
                }
                val prefs = getSharedPreferences("MindLockPrefs", Context.MODE_PRIVATE)
                prefs.edit().putLong("focus_end_time_millis", endTimeMillis).apply()

                if (endTimeMillis > System.currentTimeMillis()) {
                    try { startLockTask() } catch(e: Exception) {}
                } else {
                    try { stopLockTask() } catch(e: Exception) {}
                }
                
                result.success(true)
            } else if (call.method == "stopStrictKiosk") {
                try { stopLockTask() } catch(e: Exception) {}
                result.success(true)
            } else if (call.method == "checkPermissions") {
                val usage = hasUsageStatsPermission(this)
                val accessibility = isAccessibilityServiceEnabled(this, AppBlockerService::class.java)
                val notificationAccess = isNotificationServiceEnabled(this)
                result.success(mapOf("usage" to usage, "accessibility" to accessibility, "notificationAccess" to notificationAccess))
            } else if (call.method == "requestUsagePermission") {
                val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
                startActivity(intent)
                result.success(true)
            } else if (call.method == "requestAccessibilityPermission") {
                val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                startActivity(intent)
                result.success(true)
            } else if (call.method == "requestNotificationAccess") {
                val intent = Intent("android.settings.ACTION_NOTIFICATION_LISTENER_SETTINGS")
                startActivity(intent)
                result.success(true)
            } else if (call.method == "bypassReels") {
                val minutesArg = call.argument<Any>("minutes")
                val minutes = when (minutesArg) {
                    is Int -> minutesArg
                    else -> 0
                }
                val prefs = getSharedPreferences("MindLockPrefs", Context.MODE_PRIVATE)
                val currentCount = prefs.getInt("reels_bypass_count", 0)
                
                val lastBypassDate = prefs.getString("reels_bypass_date", "")
                val currentDate = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.getDefault()).format(java.util.Date())
                
                val newCount = if (lastBypassDate != currentDate) 1 else currentCount + 1

                val expiryTime = System.currentTimeMillis() + (minutes * 60 * 1000L)
                prefs.edit()
                    .putLong("reels_bypass_expiry_time", expiryTime)
                    .putInt("reels_bypass_count", newCount)
                    .putString("reels_bypass_date", currentDate)
                    .apply()
                result.success(true)
            } else if (call.method == "getReelsBypassCount") {
                val prefs = getSharedPreferences("MindLockPrefs", Context.MODE_PRIVATE)
                val lastBypassDate = prefs.getString("reels_bypass_date", "")
                val currentDate = java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.getDefault()).format(java.util.Date())
                
                if (lastBypassDate != currentDate) {
                    prefs.edit().putInt("reels_bypass_count", 0).putString("reels_bypass_date", currentDate).apply()
                    result.success(0)
                } else {
                    result.success(prefs.getInt("reels_bypass_count", 0))
                }
            } else if (call.method == "toggleReelsBlocker") {
                val enabled = call.argument<Boolean>("enabled") ?: true
                val prefs = getSharedPreferences("MindLockPrefs", Context.MODE_PRIVATE)
                prefs.edit().putBoolean("reels_blocker_enabled", enabled).apply()
                result.success(true)
            } else if (call.method == "forceCloseApp") {
                val packageName = call.argument<String>("packageName") ?: ""
                try {
                    val am = getSystemService(Context.ACTIVITY_SERVICE) as android.app.ActivityManager
                    am.killBackgroundProcesses(packageName)
                    result.success(true)
                } catch (e: Exception) {
                    result.success(false)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun hasUsageStatsPermission(context: Context): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as android.app.AppOpsManager
        val mode = appOps.checkOpNoThrow(
            android.app.AppOpsManager.OPSTR_GET_USAGE_STATS,
            android.os.Process.myUid(),
            context.packageName
        )
        return mode == android.app.AppOpsManager.MODE_ALLOWED
    }

    private fun isNotificationServiceEnabled(context: Context): Boolean {
        val cn = ComponentName(context, NotificationBlockerService::class.java)
        val flat = Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners")
        return flat != null && flat.contains(cn.flattenToString())
    }

    private fun isAccessibilityServiceEnabled(context: Context, accessibilityService: Class<*>): Boolean {
        var accessibilityEnabled = 0
        val service = context.packageName + "/" + accessibilityService.canonicalName
        try {
            accessibilityEnabled = Settings.Secure.getInt(
                context.applicationContext.contentResolver,
                Settings.Secure.ACCESSIBILITY_ENABLED
            )
        } catch (e: Settings.SettingNotFoundException) {
            return false
        }
        val mStringColonSplitter = TextUtils.SimpleStringSplitter(':')
        if (accessibilityEnabled == 1) {
            val settingValue = Settings.Secure.getString(
                context.applicationContext.contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
            )
            if (settingValue != null) {
                mStringColonSplitter.setString(settingValue)
                while (mStringColonSplitter.hasNext()) {
                    val accessibilityServiceStr = mStringColonSplitter.next()
                    if (accessibilityServiceStr.equals(service, ignoreCase = true)) {
                        return true
                    }
                }
            }
        }
        return false
    }
}
