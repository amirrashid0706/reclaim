package com.example.reclaim

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.util.Log
import android.view.accessibility.AccessibilityEvent

class AppLockAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "AppLockAccessibility"
        
        // Tier 1: All apps being monitored
        private var monitoredPackages: Set<String> = emptySet()
        
        // Tier 2: Apps that are confirmed to be overtime
        private var blockedPackages: Set<String> = emptySet()
        
        // Temporary ignore list to prevent re-lock race conditions
        private var tempIgnorePackages: MutableMap<String, Long> = mutableMapOf()
        
        private var currentForegroundPackage: String? = null
        private var instance: AppLockAccessibilityService? = null

        fun updateMonitoredPackages(packages: Set<String>) {
            monitoredPackages = packages
            Log.d(TAG, "NATIVE: Monitored list updated: $monitoredPackages")
            // Re-check current app against the new monitored list
            instance?.checkMonitoring(currentForegroundPackage)
        }
        
        fun updateBlockedPackages(packages: Set<String>) {
            // Clean up expired ignores
            val now = System.currentTimeMillis()
            tempIgnorePackages.entries.removeIf { it.value < now }

            // Filter out apps that are in the ignore window
            val filteredPackages = packages.filter { !tempIgnorePackages.containsKey(it) }.toSet()
            
            blockedPackages = filteredPackages
            Log.d(TAG, "NATIVE: Blocked list updated: $blockedPackages (Raw: $packages, Ignores: ${tempIgnorePackages.keys})")
            
            // Immediate check if the app currently in foreground just became blocked
            instance?.checkBlocking(currentForegroundPackage)
        }

        fun unblockApp(packageName: String) {
            // Ignore this app for the next 5 seconds to allow Flutter engines to sync
            tempIgnorePackages[packageName] = System.currentTimeMillis() + 5000
            blockedPackages = blockedPackages.filter { it != packageName }.toSet()
            Log.d(TAG, "NATIVE: Explicitly unblocked $packageName for 5s")
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent) {
        val eventType = event.eventType
        val packageName = event.packageName?.toString() ?: ""
        
        if (eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            if (packageName.isEmpty()) return
            
            Log.d(TAG, "EVENT: Window state changed to $packageName")
            currentForegroundPackage = packageName
            
            // Never block the Reclaim app itself
            if (packageName == "com.example.reclaim") return
            
            // 1. Check if it's already in the blocked list
            if (checkBlocking(packageName)) return
            
            // 2. Otherwise check if it's monitored (to trigger a Flutter usage refresh)
            checkMonitoring(packageName)
        }
    }

    private fun checkBlocking(packageName: String?): Boolean {
        if (packageName == null || packageName == "com.example.reclaim") return false
        
        if (blockedPackages.contains(packageName)) {
            Log.d(TAG, "TRIGGER: $packageName is blocked. Launching LockActivity.")
            triggerLock(packageName)
            return true
        }
        return false
    }

    private fun checkMonitoring(packageName: String?) {
        if (packageName == null || packageName == "com.example.reclaim") return
        
        if (monitoredPackages.contains(packageName) && !blockedPackages.contains(packageName)) {
            Log.d(TAG, "SIGNAL: $packageName is monitored. Notifying Flutter.")
            MainActivity.signalMonitoredAppForeground(packageName)
        }
    }

    private fun triggerLock(packageName: String) {
        val intent = Intent(this, LockActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
            addFlags(Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
            putExtra("blocked_package", packageName)
        }
        startActivity(intent)
    }

    override fun onInterrupt() {}

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        Log.d(TAG, "Accessibility Service Connected")
    }

    override fun onDestroy() {
        super.onDestroy()
        instance = null
    }
}
