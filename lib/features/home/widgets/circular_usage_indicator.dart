import 'dart:math';
import 'package:flutter/material.dart';

class CircularUsageIndicator extends StatelessWidget {
  final Duration usage;
  final Duration limit;

  const CircularUsageIndicator({
    super.key,
    required this.usage,
    required this.limit,
  });

  @override
  Widget build(BuildContext context) {
    double progress = 0.0;
    if (limit.inMinutes > 0) {
      progress = usage.inMinutes / limit.inMinutes;
      // Cap at 1.0 for the visual arc, but we might want to show overage differently?
      // Design shows a simple arc.
      if (progress > 1.0) progress = 1.0;
    }

    return SizedBox(
      width: 200,
      height: 200,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background Circle
          SizedBox(
            width: 200,
            height: 200,
            child: CircularProgressIndicator(
              value: 1.0,
              strokeWidth: 24,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.grey.shade200),
              strokeCap: StrokeCap.round,
            ),
          ),
          // Gradient Progress Arc
          SizedBox(
            width: 200,
            height: 200,
            child: CustomPaint(
              painter: _GradientCircularProgressPainter(
                progress: progress,
                strokeWidth: 24,
                gradient: const LinearGradient(
                  colors: [Color(0xFF67E0B6), Color(0xFF4C9EA8)], // Teal/Green gradient from screenshot
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          // Inner Text
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "${usage.inMinutes}m",
                style: const TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  fontFamily: 'Inter',
                  height: 1.0, 
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "of ${limit.inHours}h limit",
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey.shade500,
                  fontFamily: 'Inter',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GradientCircularProgressPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Gradient gradient;

  _GradientCircularProgressPainter({
    required this.progress,
    required this.strokeWidth,
    required this.gradient,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..shader = gradient.createShader(rect);

    // Start from top (-pi/2)
    canvas.drawArc(rect, -pi / 2, 2 * pi * progress, false, paint);
  }

  @override
  bool shouldRepaint(covariant _GradientCircularProgressPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
