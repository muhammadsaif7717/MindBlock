package com.mindlock.app

import android.accessibilityservice.AccessibilityService
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.view.accessibility.AccessibilityEvent
import android.util.Log

class AppBlockerService : AccessibilityService() {

    private val TAG = "AppBlockerService"
    private lateinit var prefs: SharedPreferences
    private var lastReelsCheckTime = 0L

    override fun onServiceConnected() {
        super.onServiceConnected()
        prefs = getSharedPreferences("MindLockPrefs", Context.MODE_PRIVATE)
        Log.d(TAG, "Accessibility Service Connected")
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return

        val eventType = event.eventType
        val packageName = event.packageName?.toString() ?: return
        
        if (eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            // Check if Strict Focus Mode is active
            val focusEndTimeMillis = prefs.getLong("focus_end_time_millis", 0L)
            val isStrictFocusActive = System.currentTimeMillis() < focusEndTimeMillis

            if (isStrictFocusActive) {
                // In strict mode, we ONLY allow our app and emergency dialers
                val strictWhitelist = listOf(
                    "com.android.systemui", // Prevent infinite loop with SystemUI
                    "com.google.android.dialer",
                    "com.samsung.android.dialer",
                    "com.android.server.telecom"
                )
                if (!packageName.startsWith("com.mindlock.app") && !strictWhitelist.contains(packageName)) {
                    Log.d(TAG, "Strict focus active! Blocking: $packageName")
                    val intent = Intent(this, MainActivity::class.java).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    }
                    startActivity(intent)
                }
                return
            }

            // Whitelist Focus Mode removed

            // Normal Blocked Apps Mode (Not Strict, Not Whitelist)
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
                        Log.d(TAG, "Blocked app detected: $packageName. Launching MindLock!")
                        launchMindLock(packageName)
                        return
                    }
                }
            }
        }

        // Reels Blocker Logic
        if (eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED || eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            val currentTime = System.currentTimeMillis()
            if (currentTime - lastReelsCheckTime > 1000) { // Max once per second
                lastReelsCheckTime = currentTime
                
                val rootNode = rootInActiveWindow
                val sourceNode = event.source
                if ((rootNode != null && isReelsActive(rootNode, packageName)) || (sourceNode != null && isReelsActive(sourceNode, packageName))) {
                    val isReelsBlockerEnabled = prefs.getBoolean("reels_blocker_enabled", false)
                    if (isReelsBlockerEnabled) {
                        val bypassExpiry = prefs.getLong("reels_bypass_expiry_time", 0L)
                        if (currentTime > bypassExpiry) {
                            Log.d(TAG, "Reels detected! Blocking...")
                            launchReelsBlocker()
                        }
                    }
                }
            }
        }
    }

    private fun isReelsActive(node: android.view.accessibility.AccessibilityNodeInfo?, packageName: String): Boolean {
        if (node == null) return false
        val pkg = packageName.lowercase()
        
        // Never block our own app
        if (pkg.contains("mindlock")) return false
        
        // 1. Pure Short Video Apps (Block the whole app)
        val pureShortVideoPackages = listOf(
            "tiktok", "zhiliaoapp", "trill", "aweme", "bytedance", "tt.creator", // TikTok family
            "kwai", "kuaishou", "smile.gifmaker", // Kwai family
            "video.like", // Likee
            "sharechat", "mohalla.video", "eterno.shortvideos", "chingari", "takatak", "triller", "lomotif", // Indian/Global
            "bigo.live" // Live/Shorts
        )
        if (pureShortVideoPackages.any { pkg.contains(it) }) {
            return true
        }

        val viewId = node.viewIdResourceName?.lowercase() ?: ""
        val contentDesc = node.contentDescription?.toString()?.lowercase() ?: ""
        val text = node.text?.toString()?.lowercase() ?: ""
        
        // 2. Specific Social Media Apps that have "Reels/Shorts" sections
        if (pkg.contains("com.android.chrome")) {
            if (viewId.contains("url_bar")) {
                if (text.contains("youtube.com/shorts") || 
                    text.contains("facebook.com/reel") || 
                    text.contains("instagram.com/reel")) {
                    return true
                }
            }
        }

        if (pkg.contains("facebook.katana") || pkg.contains("facebook.orca")) {
            val fbReelsIds = listOf(
                "reels_video_player", "clips_video_container", "reels_viewer", "immersive_video_player", "swipeable_video"
            )
            if (fbReelsIds.any { viewId.contains(it) } && isFullscreenNode(node)) {
                return true
            }
            if ((contentDesc.contains("play current reel") || contentDesc.contains("reel details") || 
                contentDesc.contains("view reel by") || contentDesc.contains("reels profile")) && isFullscreenNode(node)) {
                return true
            }
        }

        if (pkg.contains("instagram.android") || pkg.contains("instagram.lite")) {
            if ((viewId.contains("clips_video_container") || viewId.contains("reel_viewer") || viewId.contains("root_clips_layout")) && isFullscreenNode(node)) {
                return true
            }
        }

        if (pkg.contains("youtube")) {
            if (viewId.contains("shorts_player") || viewId.contains("reel_watch_fragment_root") || viewId.contains("reel_recycler") || contentDesc.contains("shorts player")) {
                return true
            }
        }

        if (pkg.contains("twitter.android") || pkg.contains("x.android")) {
            if (viewId.contains("immersive_video") || viewId.contains("swipeable_video")) {
                return true
            }
        }

        if (pkg.contains("snapchat.android")) {
            if (viewId.contains("spotlight") || viewId.contains("discover_video") || contentDesc.contains("spotlight")) {
                return true
            }
        }

        if (pkg.contains("pinterest")) {
            if (viewId.contains("idea_pin") || viewId.contains("story_pin") || contentDesc.contains("idea pin")) {
                return true
            }
        }

        // 3. Generic Catch-All for other Social Media Apps (Reddit, VK, Line, LinkedIn, Tumblr, etc.)
        val otherSocialMedia = listOf(
            "reddit.frontpage", "vkontakte.android", "jp.naver.line.android", "tencent.mm", "linkedin.android", "tumblr"
        )
        if (otherSocialMedia.any { pkg.contains(it) }) {
            val reelsKeywords = listOf("reels_viewer", "shorts_player", "clips_video", "spotlight_video", "immersive_video", "swipeable_video", "short_video")
            if (reelsKeywords.any { viewId.contains(it) }) {
                return true
            }
        }

        // 4. Fallback check for tabs being actively selected
        if (node.isSelected && (contentDesc.contains("reels") || contentDesc.contains("shorts") || text.contains("reels") || text.contains("shorts"))) {
            return true
        }

        for (i in 0 until node.childCount) {
            if (isReelsActive(node.getChild(i), packageName)) return true
        }
        return false
    }

    private fun isFullscreenNode(node: android.view.accessibility.AccessibilityNodeInfo): Boolean {
        val rect = android.graphics.Rect()
        node.getBoundsInScreen(rect)
        val displayMetrics = android.content.res.Resources.getSystem().displayMetrics
        val screenHeight = displayMetrics.heightPixels
        val screenWidth = displayMetrics.widthPixels
        
        return rect.height() >= (screenHeight * 0.85) && rect.width() >= (screenWidth * 0.90)
    }

    private fun launchReelsBlocker() {
        val intent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
            putExtra("isReelsBlock", true)
        }
        startActivity(intent)
    }

    private fun launchMindLock(blockedPackage: String) {
        val intent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
            putExtra("isBlockedApp", true)
            putExtra("blockedPackageName", blockedPackage)
        }
        startActivity(intent)
    }

    override fun onInterrupt() {
        Log.d(TAG, "Accessibility Service Interrupted")
    }
}
