import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';


class SettingsProvider with ChangeNotifier {
  Duration _dailyLimit = const Duration(hours: 1);
  ThemeMode _themeMode = ThemeMode.dark; // Default to dark
  bool _isFocusModeEnabled = false;
  
  bool get isFocusModeEnabled => _isFocusModeEnabled;

  int _extensionsUsed = 0;
  Duration _extensionTime = Duration.zero;
  List<String> _monitoredPackages = [];
  
  // Manual tracking: Package Name -> Seconds Used Today
  Map<String, int> _manualUsageSeconds = {};
  Map<String, int> _customPackageLimits = {};

  Map<String, int> get manualUsageSeconds => _manualUsageSeconds;
  Map<String, int> get customPackageLimits => _customPackageLimits;

  /// The user-configured base limit (without any extensions earned this session).
  Duration get dailyLimitBase => _dailyLimit;
  /// The effective limit including any extensions earned via challenges.
  Duration get dailyLimit => _dailyLimit + _extensionTime;

  /// Returns the effective limit for a specific package.
  /// If a custom limit exists for this package, it's used. Otherwise, global dailyLimit is used.
  Duration getLimitForPackage(String packageName) {
    if (_customPackageLimits.containsKey(packageName)) {
      return Duration(minutes: _customPackageLimits[packageName]!);
    }
    return dailyLimit;
  }

  ThemeMode get themeMode => _themeMode;
  List<String> get monitoredPackages => _monitoredPackages;
  int get extensionsUsed => _extensionsUsed;

  SettingsProvider() {
    _loadSettings();
  }

  void _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await refresh(prefs: prefs);
  }

  /// Reloads settings from disk. If [notify] is true, calls notifyListeners().
  /// Use [notify: false] when calling from the background service to avoid loops.
  Future<void> refresh({SharedPreferences? prefs, bool notify = true}) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    await p.reload(); // Ensure we see changes from other engines/isolates

    final now = DateTime.now();
    final todayStr = "${now.year}-${now.month}-${now.day}";
    final lastDate = p.getString('last_usage_date');

    // Handle day reset logic
    if (lastDate != todayStr) {
      _extensionTime = Duration.zero;
      _extensionsUsed = 0;
      _customPackageLimits = {};
      _manualUsageSeconds = {};
      // Note: We don't save immediately here to avoid write collisions during refresh,
      // but the local state is cleared.
    } else {
      // Load extension stats if same day
      final extMinutes = p.getInt('extension_time_minutes') ?? 0;
      _extensionTime = Duration(minutes: extMinutes);
      _extensionsUsed = p.getInt('extensions_used') ?? 0;
      
      _loadManualUsage(p);
      _loadCustomLimits(p);
    }

    final minutes = p.getInt('daily_limit_minutes') ?? 60;
    _dailyLimit = Duration(minutes: minutes);

    final themeIndex = p.getInt('theme_mode_index') ?? 2;
    _themeMode = ThemeMode.values.length > themeIndex ? ThemeMode.values[themeIndex] : ThemeMode.dark;

    _monitoredPackages = p.getStringList('monitored_packages') ?? [];
    _isFocusModeEnabled = p.getBool('is_focus_mode_enabled') ?? false;

    if (notify) notifyListeners();
  }

  Future<void> toggleTheme() async {
    _themeMode = _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('theme_mode_index', _themeMode.index);
    notifyListeners();
  }

  Future<void> setDailyLimit(Duration duration) async {
    _dailyLimit = duration;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('daily_limit_minutes', duration.inMinutes);
    notifyListeners();
  }


  Future<void> toggleAppMonitoring(String packageName) async {
    if (_monitoredPackages.contains(packageName)) {
      _monitoredPackages.remove(packageName);
    } else {
      _monitoredPackages.add(packageName);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('monitored_packages', _monitoredPackages);
    notifyListeners();
  }

  void addExtension(Duration duration) {
    _extensionTime += duration;
    _extensionsUsed++;
    _saveExtensionStats();
    notifyListeners();
  }

  Future<void> _saveExtensionStats() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final todayStr = "${now.year}-${now.month}-${now.day}";
    
    await prefs.setString('last_usage_date', todayStr);
    await prefs.setInt('extension_time_minutes', _extensionTime.inMinutes);
    await prefs.setInt('extensions_used', _extensionsUsed);
  }

  // --- Manual Tracking Methods ---

  Future<void> updateUsage(String packageName, int seconds) async {
    _manualUsageSeconds[packageName] = (_manualUsageSeconds[packageName] ?? 0) + seconds;
    
    // Check for day change? (Simple version: reset in load if day is different)
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final todayStr = "${now.year}-${now.month}-${now.day}";
    
    await prefs.setString('last_usage_date', todayStr);
    
    // Save map as json string
    await prefs.setString('manual_usage_json', jsonEncode(_manualUsageSeconds));
    
    notifyListeners();
  }

  void _loadManualUsage(SharedPreferences prefs) {
    final lastDate = prefs.getString('last_usage_date');
    final now = DateTime.now();
    final todayStr = "${now.year}-${now.month}-${now.day}";

    if (lastDate != todayStr) {
      _manualUsageSeconds = {};
      return;
    }

    final usageJson = prefs.getString('manual_usage_json');
    if (usageJson != null) {
      try {
        final decoded = jsonDecode(usageJson) as Map<String, dynamic>;
        _manualUsageSeconds = decoded.map((key, value) => MapEntry(key, value as int));
      } catch (e) {
        _manualUsageSeconds = {};
      }
    }
  }

  void setFocusMode(bool value) async {
    if (_isFocusModeEnabled != value) {
      _isFocusModeEnabled = value;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_focus_mode_enabled', value);
      notifyListeners();
    }
  }

  void toggleFocusMode() async {
    _isFocusModeEnabled = !_isFocusModeEnabled;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_focus_mode_enabled', _isFocusModeEnabled);
    notifyListeners();
  }

  /// Sets a specific limit for a package (current usage + extension).
  Future<void> setPackageExtension(String packageName, int currentUsageMinutes, int extensionMinutes) async {
    final newLimit = currentUsageMinutes + extensionMinutes;
    _customPackageLimits[packageName] = newLimit;
    
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final todayStr = "${now.year}-${now.month}-${now.day}";
    
    await prefs.setString('last_usage_date', todayStr);
    await prefs.setString('custom_package_limits_json', jsonEncode(_customPackageLimits));
    
    notifyListeners();
  }

  void _loadCustomLimits(SharedPreferences prefs) {
    final lastDate = prefs.getString('last_usage_date');
    final now = DateTime.now();
    final todayStr = "${now.year}-${now.month}-${now.day}";

    if (lastDate != todayStr) {
      _customPackageLimits = {};
      return;
    }

    final customJson = prefs.getString('custom_package_limits_json');
    if (customJson != null) {
      try {
        final decoded = jsonDecode(customJson) as Map<String, dynamic>;
        _customPackageLimits = decoded.map((key, value) => MapEntry(key, value as int));
      } catch (e) {
        _customPackageLimits = {};
      }
    }
  }
}
