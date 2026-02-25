package com.example.reclaim

import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Full-screen FlutterActivity that renders the LockScreen widget.
 * Launched by AppLockAccessibilityService when a blocked app is detected.
 */
class LockActivity : FlutterActivity() {

    private var blockedPackage: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Show over the device lock screen and wake the screen if needed
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            )
        }
        
        // Prevent touches from passing through to the app behind
        window.addFlags(WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL)
        
        // Extract the blocked package name
        blockedPackage = intent.getStringExtra("blocked_package")
        Log.d("LockActivity", "Locked app detected: $blockedPackage")

        super.onCreate(savedInstanceState)
    }

    /**
     * Set up the MethodChannel for the LockActivity's own Flutter engine.
     * This is required because AppBackgroundService runs in this engine too.
     */
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        val binaryMessenger = flutterEngine.dartExecutor.binaryMessenger
        
        // Handle common lock & monitoring methods so AppBackgroundService doesn't crash
        MethodChannel(binaryMessenger, "reclaim/app_lock")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getBlockedPackage" -> {
                        result.success(blockedPackage)
                    }
                    "unblockApp" -> {
                        val pkg = call.argument<String>("packageName")
                        if (pkg != null) {
                            AppLockAccessibilityService.unblockApp(pkg)
                        }
                        result.success(null)
                    }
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
                        // This activity is only launched if the service is enabled (usually)
                        result.success(true) 
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Disable the back button to keep the user locked in until challenge is completed.
     */
    @Suppress("DEPRECATION")
    override fun onBackPressed() {
        // Do nothing - user must complete challenge to dismiss
    }

    /**
     * Override finish to provide a smooth fade-out transition.
     */
    override fun finish() {
        super.finish()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            overrideActivityTransition(
                OVERRIDE_TRANSITION_CLOSE,
                0, // No entrance animation for what's behind
                android.R.anim.fade_out
            )
        } else {
            @Suppress("DEPRECATION")
            overridePendingTransition(0, android.R.anim.fade_out)
        }
    }

    /** Tell Flutter which initial route to load in this Activity. */
    override fun getInitialRoute(): String = "/lock"

    /** 
     * Use a new engine for the lock screen to ensure it loads fresh 
     * and doesn't conflict with MainActivity state.
     */
    override fun getCachedEngineId(): String? = null
}
