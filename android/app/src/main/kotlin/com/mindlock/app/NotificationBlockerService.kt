package com.mindlock.app

import android.content.Context
import android.content.SharedPreferences
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log

class NotificationBlockerService : NotificationListenerService() {
    private val TAG = "NotificationBlockerService"
    private lateinit var prefs: SharedPreferences

    override fun onCreate() {
        super.onCreate()
        prefs = getSharedPreferences("MindLockPrefs", Context.MODE_PRIVATE)
        Log.d(TAG, "Notification Blocker Service Created")
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        val packageName = sbn.packageName
        
        // 1. Strict Focus Mode Check
        val focusEndTimeMillis = prefs.getLong("focus_end_time_millis", 0L)
        val isStrictFocusActive = System.currentTimeMillis() < focusEndTimeMillis
        if (isStrictFocusActive) {
            val strictWhitelist = listOf(
                "com.android.systemui",
                "com.google.android.dialer",
                "com.samsung.android.dialer",
                "com.android.server.telecom"
            )
            if (!packageName.startsWith("com.mindlock.app") && !strictWhitelist.contains(packageName)) {
                cancelNotification(sbn.key)
                Log.d(TAG, "Canceled notification from $packageName (Strict Mode)")
                return
            }
        }

        // Whitelist Mode removed

        // 3. Block Mode Check
        val isBlockModeEnabled = prefs.getBoolean("block_mode_enabled", false)
        if (isBlockModeEnabled) {
            val normalWhitelist = listOf(
                "com.android.systemui",
                "com.google.android.dialer",
                "com.samsung.android.dialer",
                "com.android.server.telecom"
            )

            if (!packageName.startsWith("com.mindlock.app") && !normalWhitelist.contains(packageName)) {
                val blockedAppsString = prefs.getString("blocked_apps", "") ?: ""
                val blockedAppsList = blockedAppsString.split(",").filter { it.isNotEmpty() }

                if (blockedAppsList.contains(packageName)) {
                    cancelNotification(sbn.key)
                    Log.d(TAG, "Canceled notification from $packageName (Block Mode)")
                    return
                }
            }
        }
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification) {
        // Not needed
    }
}
