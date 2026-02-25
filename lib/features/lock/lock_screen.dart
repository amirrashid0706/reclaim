import 'package:flutter/material.dart';
import 'package:usage_stats/usage_stats.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'leaf_verification_screen.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/app_background_service.dart';
import '../../core/theme.dart';

class LockScreen extends StatefulWidget {
  static bool isShown = false;
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> with TickerProviderStateMixin {
  static const _lockChannel = MethodChannel('reclaim/app_lock');
  static const _overlayChannel = MethodChannel('reclaim/overlay');
  bool _launching = false;
  String? _blockedPackage;

  late AnimationController _exitController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    LockScreen.isShown = true;
    _fetchBlockedPackage();

    _exitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );

    _fadeAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _exitController, curve: Curves.easeOut),
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _exitController, curve: Curves.easeOut),
    );
  }

  Future<void> _fetchBlockedPackage() async {
    try {
      final String? pkg = await _lockChannel.invokeMethod<String>('getBlockedPackage');
      setState(() => _blockedPackage = pkg);
      print("FLUTTER: LockScreen detected blocked package: $_blockedPackage");
    } catch (e) {
      print("FLUTTER: Error fetching blocked package: $e");
    }
  }

  @override
  void dispose() {
    _exitController.dispose();
    LockScreen.isShown = false;
    super.dispose();
  }

  Future<void> _startLeafVerification() async {
    if (_launching) return;
    setState(() => _launching = true);

    // Request camera permission before pushing the verification screen
    final status = await Permission.camera.request();
    if (!status.isGranted) {
      if (mounted) {
        setState(() => _launching = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Camera permission is required for this challenge')),
        );
      }
      return;
    }

    final success = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const LeafVerificationScreen()),
    );

    if (success == true) {
      _unlock();
    } else {
      if (mounted) setState(() => _launching = false);
    }
  }

  Future<void> _unlock() async {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    
    if (_blockedPackage != null) {
      // Calculate current usage for the blocked app
      final now = DateTime.now();
      final todayStart = DateTime(now.year, now.month, now.day);
      final List<UsageInfo> stats = await UsageStats.queryUsageStats(todayStart, now);
      
      int currentUsageMinutes = 0;
      for (var info in stats) {
        if (info.packageName == _blockedPackage) {
          final usedMs = int.tryParse(info.totalTimeInForeground ?? '0') ?? 0;
          currentUsageMinutes = usedMs ~/ 60000;
          break;
        }
      }

      // Grant 1 hour from NOW (formula: current_usage + 60 minutes)
      await settings.setPackageExtension(_blockedPackage!, currentUsageMinutes, 60);
      print("FLUTTER: Granted 1h extension to $_blockedPackage. New limit: ${currentUsageMinutes + 60}m");
      
      // Immediately notify native to unblock this app and ignore it for 5s (sync window)
      await _lockChannel.invokeMethod('unblockApp', {'packageName': _blockedPackage});
    } else {
      // Fallback: grant 2 hours global extension if package unknown
      settings.addExtension(const Duration(hours: 2));
    }
    
    // Ensure the background service updates the native blocked list BEFORE we dismiss.
    final service = Provider.of<AppBackgroundService>(context, listen: false);
    await service.updateBlockedList();
    
    if (!mounted) return;

    // Start exit animation
    await _exitController.forward();

    if (!mounted) return;

    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: FadeTransition(
      opacity: _fadeAnimation,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Scaffold(
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Lock icon
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ReclaimTheme.successGreen.withOpacity(0.12),
                    ),
                    child: const Icon(
                      Icons.lock_rounded,
                      size: 52,
                      color: ReclaimTheme.successGreen,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    "Time's Up.",
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          letterSpacing: -1.0,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "You've reached your daily limit.\nFind a real leaf to unlock.",
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey,
                          height: 1.6,
                        ),
                  ),
                  const SizedBox(height: 48),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed:
                          _launching ? null : _startLeafVerification,
                      icon: const Icon(Icons.eco_rounded),
                      label: const Text("Find a Leaf to Unlock"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ReclaimTheme.successGreen,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor:
                            ReclaimTheme.successGreen.withOpacity(0.5),
                        padding:
                            const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);
  }
}
