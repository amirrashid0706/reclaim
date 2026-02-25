import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../core/providers/settings_provider.dart';
import '../lock/lock_screen.dart';
import 'select_apps_screen.dart';

const _overlayChannel = MethodChannel('reclaim/overlay');

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);

    return Scaffold(
      backgroundColor: ReclaimTheme.background,
      appBar: AppBar(
        title: const Text(
          "Settings",
          style: TextStyle(
            color: ReclaimTheme.primaryText,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text(
            "MAINTENANCE",
            style: TextStyle(
              color: Colors.grey,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ReclaimTheme.accentGray),
            ),
            child: SwitchListTile(
              title: const Text(
                "Focus Mode",
                style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16),
              ),
              subtitle: const Text("Enable app restrictions and monitoring"),
              value: settings.isFocusModeEnabled,
              activeColor: ReclaimTheme.successGreen,
              onChanged: (val) => settings.setFocusMode(val),
            ),
          ),
          const SizedBox(height: 32),
          const Text(
            "DAILY LIMIT",
            style: TextStyle(
              color: Colors.grey,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ReclaimTheme.accentGray),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      "Social Media Limit",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      "${settings.dailyLimit.inMinutes} min",
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: ReclaimTheme.primaryText,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Slider(
                  value: settings.dailyLimit.inMinutes.toDouble().clamp(1, 180),
                  min: 1,
                  max: 180,
                  divisions: 179,
                  activeColor: ReclaimTheme.primaryText,
                  inactiveColor: ReclaimTheme.accentGray,
                  onChanged: (value) {
                    settings.setDailyLimit(Duration(minutes: value.toInt()));
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          const Text(
            "MONITORED APPS",
            style: TextStyle(
              color: Colors.grey,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ReclaimTheme.accentGray),
            ),
            child: ListTile(
              title: const Text("Select Apps to Restrict"),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const SelectAppsScreen(),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 32),
          const Text(
            "PERMISSIONS",
            style: TextStyle(
              color: Colors.grey,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: ReclaimTheme.accentGray),
            ),
            child: ListTile(
              leading: const Icon(Icons.layers_rounded, color: ReclaimTheme.successGreen),
              title: const Text("Display over other apps"),
              subtitle: const Text(
                "Required for lock overlay to appear over blocked apps",
                style: TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.open_in_new, size: 16, color: Colors.grey),
              onTap: () async {
                try {
                  // Ask native to open ACTION_MANAGE_OVERLAY_PERMISSION
                  await _overlayChannel.invokeMethod('openOverlaySettings');
                } catch (_) {
                  // Fallback: ignore if not handled
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
