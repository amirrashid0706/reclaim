import 'package:device_apps/device_apps.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:usage_stats/usage_stats.dart';
import '../../core/theme.dart';
import '../../core/providers/settings_provider.dart';

const _overlayChannel = MethodChannel('reclaim/overlay');
const _lockChannel = MethodChannel('reclaim/app_lock');

class SelectAppsScreen extends StatefulWidget {
  const SelectAppsScreen({super.key});

  @override
  State<SelectAppsScreen> createState() => _SelectAppsScreenState();
}

class _SelectAppsScreenState extends State<SelectAppsScreen> {
  List<Application> _apps = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  Future<void> _loadApps() async {
    List<Application> apps = await DeviceApps.getInstalledApplications(
      includeAppIcons: true,
      includeSystemApps: true,
      onlyAppsWithLaunchIntent: true,
    );
    apps.sort((a, b) => a.appName.toLowerCase().compareTo(b.appName.toLowerCase()));
    if (mounted) {
      setState(() {
        _apps = apps;
        _isLoading = false;
      });
    }
  }

  /// Shows a bottom-sheet when the user toggles an app ON.
  /// Lets them set daily time and checks/requests required permissions.
  Future<void> _showAppSetupSheet(
    BuildContext context,
    Application app,
    SettingsProvider settings,
  ) async {
    // Start with the current daily limit (in minutes)
    int selectedMinutes = settings.dailyLimitBase.inMinutes;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return _AppSetupSheet(
          app: app,
          initialMinutes: selectedMinutes,
          onConfirm: (int minutes) async {
            // 1. Save the chosen daily limit
            await settings.setDailyLimit(Duration(minutes: minutes));

            // 2. Add the app to monitored list
            if (!settings.monitoredPackages.contains(app.packageName)) {
              await settings.toggleAppMonitoring(app.packageName);
            }

            // 3. Ensure Focus Mode is active
            settings.setFocusMode(true);

            // 4. Request Usage Stats permission if not granted
            final hasUsage = await UsageStats.checkUsagePermission() ?? false;
            if (!hasUsage) {
              await UsageStats.grantUsagePermission();
            }

            // 4. Request Display Over Other Apps permission via native
            try {
              await _overlayChannel.invokeMethod('openOverlaySettings');
            } catch (_) {}

            if (ctx.mounted) Navigator.pop(ctx);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          "Select Apps to Restrict",
          style: TextStyle(color: theme.colorScheme.onSurface, fontWeight: FontWeight.bold),
        ),
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.colorScheme.onSurface),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _apps.length,
              itemBuilder: (context, index) {
                final app = _apps[index];
                if (app is! ApplicationWithIcon) return const SizedBox.shrink();

                final isSelected =
                    settings.monitoredPackages.contains(app.packageName);

                return ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(app.icon, width: 42, height: 42),
                  ),
                  title: Text(
                    app.appName,
                    style: TextStyle(
                      color: theme.colorScheme.onSurface,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: isSelected
                      ? Text(
                          "Limit: ${settings.dailyLimitBase.inMinutes} min/day",
                          style: TextStyle(
                            fontSize: 12,
                            color: ReclaimTheme.successGreen,
                          ),
                        )
                      : null,
                  trailing: Switch(
                    value: isSelected,
                    activeColor: ReclaimTheme.successGreen,
                    onChanged: (val) async {
                      if (val) {
                        // Turning ON — show setup sheet
                        await _showAppSetupSheet(context, app, settings);
                      } else {
                        // Turning OFF — just remove
                        await settings.toggleAppMonitoring(app.packageName);
                      }
                    },
                  ),
                );
              },
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// Setup bottom-sheet widget
// ---------------------------------------------------------------------------

class _AppSetupSheet extends StatefulWidget {
  final Application app;
  final int initialMinutes;
  final Future<void> Function(int minutes) onConfirm;

  const _AppSetupSheet({
    required this.app,
    required this.initialMinutes,
    required this.onConfirm,
  });

  @override
  State<_AppSetupSheet> createState() => _AppSetupSheetState();
}

class _AppSetupSheetState extends State<_AppSetupSheet> {
  late double _minutes;
  bool _isLoading = false;

  // Permission states
  bool? _hasUsageStats;
  bool? _hasOverlay;
  bool? _hasAccessibility;
  bool? _isIgnoringBattery;

  @override
  void initState() {
    super.initState();
    _minutes = widget.initialMinutes.toDouble().clamp(1, 180);
    _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    final hasUsage = await UsageStats.checkUsagePermission() ?? false;
    bool hasOverlay = false;
    bool hasAccessibility = false;
    bool isIgnoringBattery = false;
    
    try {
      hasOverlay = await _overlayChannel.invokeMethod<bool>('hasOverlayPermission') ?? false;
      hasAccessibility = await _lockChannel.invokeMethod<bool>('isAccessibilityServiceEnabled') ?? false;
      isIgnoringBattery = await _lockChannel.invokeMethod<bool>('isIgnoringBatteryOptimizations') ?? false;
    } catch (_) {}

    if (mounted) {
      setState(() {
        _hasUsageStats = hasUsage;
        _hasOverlay = hasOverlay;
        _hasAccessibility = hasAccessibility;
        _isIgnoringBattery = isIgnoringBattery;
      });
    }
  }

  String _formatMinutes(double mins) {
    final m = mins.round();
    if (m < 60) return '${m}m';
    final h = m ~/ 60;
    final rem = m % 60;
    return rem == 0 ? '${h}h' : '${h}h ${rem}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final app = widget.app;
    final icon = app is ApplicationWithIcon ? app.icon : null;

    final bool allGranted = (_hasUsageStats ?? false) && (_hasOverlay ?? false);

    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 32,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle bar
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade400,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // App identity
          Row(
            children: [
              if (icon != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(icon, width: 48, height: 48),
                ),
              if (icon != null) const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      app.appName,
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      "Set your daily limit",
                      style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),

          // --- Time Limit Picker ---
          Text(
            "DAILY LIMIT",
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.grey,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _formatMinutes(_minutes),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: ReclaimTheme.successGreen,
                ),
              ),
              Text(
                "per day",
                style: theme.textTheme.bodyMedium?.copyWith(color: Colors.grey),
              ),
            ],
          ),
          Slider(
            value: _minutes,
            min: 1,
            max: 180,
            divisions: 179,
            activeColor: ReclaimTheme.successGreen,
            inactiveColor: ReclaimTheme.successGreen.withOpacity(0.2),
            onChanged: (v) => setState(() => _minutes = v),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("1m", style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey)),
              Text("3h", style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey)),
            ],
          ),
          const SizedBox(height: 28),

          // --- Permissions ---
          Text(
            "PERMISSIONS",
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.grey,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 12),

          _PermissionTile(
            icon: Icons.bar_chart_rounded,
            label: "Usage Access",
            description: "Tracks how long you use each app",
            isGranted: _hasUsageStats,
            onGrant: () async {
              await UsageStats.grantUsagePermission();
              await _checkPermissions();
            },
          ),
          const SizedBox(height: 8),
          _PermissionTile(
            icon: Icons.layers_rounded,
            label: "Display Over Other Apps",
            description: "Required for blocking overlays",
            isGranted: _hasOverlay,
            onGrant: () async {
              try {
                await _overlayChannel.invokeMethod('openOverlaySettings');
              } catch (_) {}
              await Future.delayed(const Duration(seconds: 1));
              await _checkPermissions();
            },
          ),
          const SizedBox(height: 8),
          _PermissionTile(
            icon: Icons.accessibility_new_rounded,
            label: "Accessibility Service",
            description: "Instant and reliable app blocking",
            isGranted: _hasAccessibility,
            onGrant: () async {
              try {
                await _lockChannel.invokeMethod('openAccessibilitySettings');
              } catch (_) {}
              await Future.delayed(const Duration(seconds: 1));
              await _checkPermissions();
            },
          ),
          const SizedBox(height: 8),
          _PermissionTile(
            icon: Icons.battery_saver_rounded,
            label: "Ignore Battery Optimization",
            description: "Prevent OS from killing the background monitor",
            isGranted: _isIgnoringBattery,
            onGrant: () async {
              try {
                await _lockChannel.invokeMethod('requestIgnoreBatteryOptimizations');
              } catch (_) {}
              await Future.delayed(const Duration(seconds: 1));
              await _checkPermissions();
            },
          ),
          const SizedBox(height: 32),

          // --- Confirm Button ---
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _isLoading
                  ? null
                  : () async {
                      if (!(_hasAccessibility ?? false)) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("Please enable Accessibility Service for reliable blocking")),
                        );
                        return;
                      }
                      setState(() => _isLoading = true);
                      await widget.onConfirm(_minutes.round());
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: (_hasAccessibility ?? false)
                    ? ReclaimTheme.successGreen
                    : theme.colorScheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      (_hasAccessibility ?? false) ? "Start Restricting" : "Grant Permissions",
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;
  final bool? isGranted;
  final VoidCallback onGrant;

  const _PermissionTile({
    required this.icon,
    required this.label,
    required this.description,
    required this.isGranted,
    required this.onGrant,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final granted = isGranted ?? false;

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: granted
              ? ReclaimTheme.successGreen.withOpacity(0.4)
              : theme.dividerColor,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Icon(
          icon,
          color: granted ? ReclaimTheme.successGreen : Colors.grey,
        ),
        title: Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          description,
          style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey),
        ),
        trailing: isGranted == null
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : granted
                ? const Icon(Icons.check_circle_rounded,
                    color: ReclaimTheme.successGreen, size: 22)
                : TextButton(
                    onPressed: onGrant,
                    child: const Text(
                      "Grant",
                      style: TextStyle(
                        color: ReclaimTheme.successGreen,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
      ),
    );
  }
}
