import 'dart:async';
import 'dart:typed_data';
import 'package:usage_stats/usage_stats.dart';
import 'package:device_apps/device_apps.dart';

class AppUsageInfo {
  final String packageName;
  final String appName;
  final Duration usage;
  final DateTime lastUsed;
  final  Uint8List? icon;

  AppUsageInfo({
    required this.packageName,
    required this.appName,
    required this.usage,
    required this.lastUsed,
    this.icon,
  });
}

class UsageService {
  Future<void> checkPermissions() async {
    // UsageStats.grantUsagePermission(); // Call this from UI, not here automatically
  }

  Future<bool> isUsagePermissionGranted() async {
    return await UsageStats.checkUsagePermission() ?? false;
  }

  Future<List<AppUsageInfo>> getDailyUsage(List<String> monitoredPackages) async {
    if (monitoredPackages.isEmpty) return [];

    DateTime now = DateTime.now();
    DateTime startOfDay = DateTime(now.year, now.month, now.day);
    DateTime endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59);

    List<UsageInfo> stats = await UsageStats.queryUsageStats(startOfDay, endOfDay);
    
    Map<String, UsageInfo> usageMap = {};
    for (var info in stats) {
      if (monitoredPackages.contains(info.packageName)) {
        // UsageStats can return multiple entries, usually we take the one with max usage or sum them?
        // Actually UsageStats creates aggregates.
        usageMap[info.packageName!] = info;
      }
    }

    List<AppUsageInfo> result = [];
    for (String packageName in monitoredPackages) {
      if (usageMap.containsKey(packageName)) {
        var info = usageMap[packageName]!;
        // Get App Name and Icon
        Application? app = await DeviceApps.getApp(packageName, includeAppIcon: true);
        String name = app?.appName ?? packageName;
        Uint8List? icon = app is ApplicationWithIcon ? app.icon : null;
        
        result.add(AppUsageInfo(
          packageName: packageName,
          appName: name,
          usage: Duration(milliseconds: int.parse(info.totalTimeInForeground!)),
          lastUsed: DateTime.fromMillisecondsSinceEpoch(int.parse(info.lastTimeUsed!)),
          icon: icon,
        ));
      }
    }
    return result;
  }
}
