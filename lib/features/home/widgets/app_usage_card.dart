import 'package:flutter/material.dart';
import 'package:device_apps/device_apps.dart';

class AppUsageCard extends StatelessWidget {
  final ApplicationWithIcon? app;
  final String packageName;
  final Duration usage;
  final bool isMock; // For design verification if app not installed

  const AppUsageCard({
    super.key,
    this.app,
    required this.packageName,
    required this.usage,
    this.isMock = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (app != null)
             Image.memory(app!.icon, width: 40, height: 40)
          else if (isMock && packageName == 'com.zhiliaoapp.musically') // TikTok mock
             _MockIcon(color: Colors.black, icon: Icons.tiktok)
          else if (isMock && packageName == 'com.instagram.android') // Insta mock
             _MockIcon(color: Colors.purple, icon: Icons.camera_alt)
          else
             Container(
               width: 40, 
               height: 40, 
               decoration: BoxDecoration(color: Colors.grey.shade200, shape: BoxShape.circle),
               child: const Icon(Icons.android, color: Colors.grey),
             ),
             
          const SizedBox(width: 12),
          Text(
            "${usage.inMinutes}m today",
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
              fontFamily: 'Inter',
            ),
          ),
        ],
      ),
    );
  }
}

class _MockIcon extends StatelessWidget {
  final Color color;
  final IconData icon;
  
  const _MockIcon({required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withOpacity(0.7), color],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: Colors.white, size: 24),
    );
  }
}
