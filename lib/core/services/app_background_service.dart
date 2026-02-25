import 'dart:async';
import 'package:flutter/services.dart';
import 'package:usage_stats/usage_stats.dart';
import '../../core/providers/settings_provider.dart';

class AppBackgroundService {
  Timer? _timer;
  final SettingsProvider _settings;

  // MethodChannel to sync monitored/blocked lists with the native Accessibility Service
  static const _lockChannel = MethodChannel('reclaim/app_lock');

  AppBackgroundService(this._settings, _) {
    print("FLUTTER: AppBackgroundService initialized.");
    // Listen for wake-up signals from the native Accessibility Service
    _lockChannel.setMethodCallHandler((call) async {
      print("FLUTTER: Received method call: ${call.method}");
      if (call.method == 'onMonitoredAppForeground') {
        final pkg = call.arguments['packageName'];
        print("FLUTTER: Monitored app foreground wakeup: $pkg");
        // A monitored app was opened — check usage immediately!
        await updateBlockedList();
      }
    });
  }

  void startMonitoring() {
    if (_timer != null && _timer!.isActive) return;
    _timer?.cancel();
    
    // Tier 1: Push monitored list to native immediately
    _syncMonitoredList();

    // Tier 2: Periodic check for apps becoming overtime while in use
    _timer = Timer.periodic(const Duration(seconds: 10), (timer) async {
      await updateBlockedList();
    });
    
    // Immediate check
    updateBlockedList();
  }

  void stopMonitoring() {
    _timer?.cancel();
    _timer = null;
  }

  /// Syncs the full list of apps being tracked (Tier 1)
  Future<void> _syncMonitoredList() async {
    final packages = _settings.isFocusModeEnabled ? _settings.monitoredPackages : [];
    await _lockChannel.invokeMethod('updateMonitoredPackages', {
      'packages': packages,
    });
  }

  /// Calculates which monitored apps are currently over their daily limit
  /// and updates the native AccessibilityService's blocked list (Tier 2).
  Future<void> updateBlockedList() async {
    // Force settings refresh from disk to handle multi-engine sync
    await _settings.refresh(notify: false);

    // If list changed, sync Tier 1 first
    await _syncMonitoredList();

    if (!_settings.isFocusModeEnabled || _settings.monitoredPackages.isEmpty) {
      await _lockChannel.invokeMethod('updateBlockedPackages', {'packages': []});
      return;
    }

    bool? granted = await UsageStats.checkUsagePermission();
    if (granted != true) return;

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    
    final List<UsageInfo> stats = await UsageStats.queryUsageStats(todayStart, now);
    final List<String> overtimePackages = [];

    for (var info in stats) {
      if (!_settings.monitoredPackages.contains(info.packageName)) continue;

      final usedMs = int.tryParse(info.totalTimeInForeground ?? '0') ?? 0;
      final usedMinutes = usedMs ~/ 60000;
      final limitMinutes = _settings.getLimitForPackage(info.packageName!).inMinutes;
      
      print("FLUTTER: App ${info.packageName} used $usedMinutes min, limit is $limitMinutes min.");

      if (usedMinutes >= limitMinutes) {
        overtimePackages.add(info.packageName!);
      }
    }

    print("FLUTTER: Overtime packages identified: $overtimePackages");

    // Push Tier 2 list to native
    await _lockChannel.invokeMethod('updateBlockedPackages', {
      'packages': overtimePackages,
    });
    print("FLUTTER: Pushed blocked list to native successfully.");
  }
}
