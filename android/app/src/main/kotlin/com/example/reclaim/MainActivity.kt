package com.example.reclaim

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.text.TextUtils
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        const val CHANNEL_OVERLAY = "reclaim/overlay"
        const val CHANNEL_LOCK = "reclaim/app_lock"
        var pendingShowLock = false
        
        private var methodChannel: MethodChannel? = null

        /** 
         * Called by AppLockAccessibilityService when a monitored app is opened.
         * We signal Flutter to check usage immediately.
         */
        fun signalMonitoredAppForeground(packageName: String) {
            methodChannel?.invokeMethod("onMonitoredAppForeground", mapOf("packageName" to packageName))
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        val binaryMessenger = flutterEngine.dartExecutor.binaryMessenger
        methodChannel = MethodChannel(binaryMessenger, CHANNEL_LOCK)

        // Existing overlay channel
        MethodChannel(binaryMessenger, CHANNEL_OVERLAY)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "showLock" -> {
                        val intent = Intent(this, LockActivity::class.java).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or
                                     Intent.FLAG_ACTIVITY_SINGLE_TOP or
                                     Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
                        }
                        startActivity(intent)
                        result.success(null)
                    }
                    "hasPendingLock" -> {
                        val pending = pendingShowLock
                        pendingShowLock = false
                        result.success(pending)
                    }
                    "dismissLock" -> result.success(null)
                    "hasOverlayPermission" -> {
                        val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            Settings.canDrawOverlays(this)
                        } else {
                            true
                        }
                        result.success(granted)
                    }
                    "openOverlaySettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName")
                            ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                            startActivity(intent)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // New Lock & Service channel
        methodChannel?.setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateMonitoredPackages" -> {
                        val packages = call.argument<List<String>>("packages")?.toSet() ?: emptySet()
                        AppLockAccessibilityService.updateMonitoredPackages(packages)
                        result.success(null)
                    }
                    "updateBlockedPackages" -> {
                        val packages = call.argument<List<String>>("packages")?.toSet() ?: emptySet()
                        AppLockAccessibilityService.updateBlockedPackages(packages)
                        result.success(null)
                    }
                    "isAccessibilityServiceEnabled" -> {
                        result.success(isAccessibilityServiceEnabled())
                    }
                    "openAccessibilitySettings" -> {
                        val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(null)
                    }
                    "isIgnoringBatteryOptimizations" -> {
                        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            result.success(pm.isIgnoringBatteryOptimizations(packageName))
                        } else {
                            result.success(true)
                        }
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                                data = Uri.parse("package:$packageName")
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun isAccessibilityServiceEnabled(): Boolean {
        val expectedComponentName = "$packageName/${AppLockAccessibilityService::class.java.canonicalName}"
        val enabledServices = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: return false
        val colonSplitter = TextUtils.SimpleStringSplitter(':')
        colonSplitter.setString(enabledServices)
        while (colonSplitter.hasNext()) {
            val componentName = colonSplitter.next()
            if (componentName.equals(expectedComponentName, ignoreCase = true)) {
                return true
            }
        }
        return false
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        checkShowLockIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        checkShowLockIntent(intent)
    }

    private fun checkShowLockIntent(intent: Intent?) {
        if (intent?.getBooleanExtra("show_lock", false) == true) {
            pendingShowLock = true
        }
    }
}
