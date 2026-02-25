import 'dart:async';
import 'package:flutter/material.dart';
import 'package:usage_stats/usage_stats.dart';
import 'settings_provider.dart';

class StatsProvider with ChangeNotifier {
  final SettingsProvider _settings;
  Timer? _timer;

  Duration _dailyUsage = Duration.zero;
  final Map<int, Duration> _weeklyUsage = {};

  Duration get dailyUsage => _dailyUsage;
  Map<int, Duration> get weeklyUsage => _weeklyUsage;

  Map<String, Duration> _appUsage = {};
  Map<String, Duration> get appUsage => _appUsage;

  List<MapEntry<String, Duration>> get topApps {
    var sortedEntries = _appUsage.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sortedEntries;
  }

  StatsProvider(this._settings) {
    _init();
  }

  void _init() {
    _fetchUsageStats();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      _fetchUsageStats();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _fetchUsageStats() async {
    if (_settings.monitoredPackages.isEmpty) {
      _dailyUsage = Duration.zero;
      _appUsage = {};
      notifyListeners();
      return;
    }

    bool? granted = await UsageStats.checkUsagePermission();
    if (granted != true) {
      notifyListeners();
      return;
    }

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    // --- Today's real OS usage ---
    final todayStats = await UsageStats.queryUsageStats(todayStart, now);

    int totalMs = 0;
    final Map<String, Duration> newAppUsage = {};

    for (var info in todayStats) {
      if (!_settings.monitoredPackages.contains(info.packageName)) continue;
      final ms = int.tryParse(info.totalTimeInForeground ?? '0') ?? 0;
      if (ms > 0) {
        totalMs += ms;
        newAppUsage[info.packageName!] = Duration(milliseconds: ms);
      }
    }

    _dailyUsage = Duration(milliseconds: totalMs);
    _appUsage = newAppUsage;

    // --- Weekly real OS usage (Mon–Sun rolling 7 days) ---
    _weeklyUsage.clear();
    for (int i = 0; i < 7; i++) {
      final day = todayStart.subtract(Duration(days: i));
      final dayEnd = i == 0 ? now : day.add(const Duration(days: 1));
      final dayStats = await UsageStats.queryUsageStats(day, dayEnd);

      int dayMs = 0;
      for (var info in dayStats) {
        if (!_settings.monitoredPackages.contains(info.packageName)) continue;
        dayMs += int.tryParse(info.totalTimeInForeground ?? '0') ?? 0;
      }
      // Map day-of-week: Monday=0 … Sunday=6
      final weekday = day.weekday - 1;
      _weeklyUsage[weekday] = Duration(milliseconds: dayMs);
    }

    notifyListeners();
  }

  Future<void> refresh() async {
    await _fetchUsageStats();
  }
}
