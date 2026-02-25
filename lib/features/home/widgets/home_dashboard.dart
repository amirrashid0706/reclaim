import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:device_apps/device_apps.dart';
import '../../../core/theme.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/providers/stats_provider.dart';
import 'circular_usage_indicator.dart';
import 'app_usage_card.dart';

class HomeDashboard extends StatefulWidget {
  const HomeDashboard({super.key});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  // Cache for app icons to avoid reloading on every build
  final Map<String, ApplicationWithIcon> _appIcons = {};

  @override
  void initState() {
    super.initState();
    _loadAppIcons();
  }

  Future<void> _loadAppIcons() async {
    final stats = Provider.of<StatsProvider>(context, listen: false);
    // We'll load icons for the top apps
    // This is a bit of a race condition if stats aren't loaded yet, but StatsProvider loads on init.
    // For a robust app, we'd listen to stats changes or logic in the provider.
    // simpler for now:
    final topApps = stats.topApps.take(2).map((e) => e.key).toList();
    if (topApps.isEmpty) return;

    Map<String, ApplicationWithIcon> icons = {};
    for (var pkg in topApps) {
      try {
        final app = await DeviceApps.getApp(pkg, true);
        if (app is ApplicationWithIcon) {
          icons[pkg] = app;
        }
      } catch (_) {}
    }
    if (mounted) {
      setState(() {
        _appIcons.addAll(icons);
      });
    }
  }

  // Re-trigger icon load if stats change significantly?
  // For now, let's rely on simple initState or a periodic check strictly for the icons if needed.
  // Actually, we can check in build if we are missing icons for top apps.

  @override
  Widget build(BuildContext context) {
    final stats = Provider.of<StatsProvider>(context);
    final settings = Provider.of<SettingsProvider>(context);

    final limit = settings.dailyLimit;
    final usage = stats.dailyUsage;
    final reclaimed = limit - usage;
    // If negative, we don't say reclaimed negative, just 0 or "Over limit" logic.
    // Design says "You reclaimed 1h 24m today."

    final reclaimedString = reclaimed.isNegative
        ? "Overview" // Fallback if over limit? Or handle differently.
        : "You reclaimed ${reclaimed.inHours}h ${reclaimed.inMinutes % 60}m today.";

    // Top apps
    final topApps = stats.topApps.take(2).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'RECLAIM',
              style: TextStyle(
                color: ReclaimTheme.successGreen,
                fontWeight: FontWeight.w900,
                fontSize: 22,
                letterSpacing: 1.2,
                fontFamily: 'Inter',
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.eco_rounded,
              color: ReclaimTheme.successGreen,
              size: 24,
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 8.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: 8),
                const Text(
                  "Welcome back",
                  style: TextStyle(
                    fontSize: 14,
                    color: ReclaimTheme.successGreen,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                    fontFamily: 'Inter',
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  reclaimed.isNegative
                      ? "You are over your limit."
                      : reclaimedString,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                    fontFamily: 'Inter',
                    letterSpacing: -0.5,
                  ),
                ),

                const SizedBox(height: 48),

                // Circular Indicator
                CircularUsageIndicator(usage: usage, limit: limit),

                const SizedBox(height: 48),

                // App Cards
                if (topApps.isNotEmpty)
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 16,
                    runSpacing: 16,
                    children: topApps.map((entry) {
                      final pkg = entry.key;
                      final duration = entry.value;
                      final app = _appIcons[pkg];

                      return AppUsageCard(
                        packageName: pkg,
                        usage: duration,
                        app: app,
                      );
                    }).toList(),
                  )
                else
                  // Empty state or mock data for visualization if requested
                  const Center(
                    child: Text(
                      "No usage data yet",
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),

                const SizedBox(height: 48),

                // Start Focus Mode Button
                SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: ElevatedButton(
                    onPressed: () {
                      settings.toggleFocusMode();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: settings.isFocusModeEnabled
                          ? Colors.red.shade600
                          : const Color(0xFF1F2937),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      settings.isFocusModeEnabled
                          ? "Stop Monitoring"
                          : "Start Focus Mode",
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'Inter',
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Add Apps Button
                TextButton.icon(
                  onPressed: () {
                    Navigator.pushNamed(context, '/select-apps');
                  },
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text(
                    "Add Apps",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Inter',
                    ),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.grey.shade600,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    backgroundColor: Colors.grey.shade100,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
