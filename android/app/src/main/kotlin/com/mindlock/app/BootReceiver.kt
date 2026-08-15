package com.mindlock.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class BootReceiver : BroadcastReceiver() {
    private val TAG = "BootReceiver"

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            Log.d(TAG, "Device booted. Checking for active Focus Session...")

            val prefs = context.getSharedPreferences("MindLockPrefs", Context.MODE_PRIVATE)
            val focusEndTimeMillis = prefs.getLong("focus_end_time_millis", 0L)
            
            if (System.currentTimeMillis() < focusEndTimeMillis) {
                Log.d(TAG, "Active Focus Session found! Relaunching MindLock...")
                
                val launchIntent = Intent(context, MainActivity::class.java).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
                }
                context.startActivity(launchIntent)
            } else {
                Log.d(TAG, "No active Focus Session. Doing nothing.")
            }
        }
    }
}
