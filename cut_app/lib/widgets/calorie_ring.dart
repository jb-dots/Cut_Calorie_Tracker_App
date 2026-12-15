// lib/widgets/calorie_ring.dart

import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'dart:math' as math;

class CalorieRing extends StatelessWidget {
  final double progress; // 0.0 to 1.0
  final double consumed;
  final bool isOver;
  final double size;

  const CalorieRing({
    super.key,
    required this.progress,
    required this.consumed,
    required this.isOver,
    this.size = 160,
  });

  @override
  Widget build(BuildContext context) {
    const accentColor = AppColors.accent;
    const overColor = AppColors.danger;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Ring painter
          CustomPaint(
            size: Size(size, size),
            painter: _RingPainter(
              progress: progress,
              ringColor: isOver ? overColor : accentColor,
              trackColor: AppColors.border,
              strokeWidth: 10,
            ),
          ),
          // Center text
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                consumed.round().toString(),
                style: const TextStyle(
                  fontFamily: 'BebasNeue',
                  fontSize: 38,
                  color: AppColors.text,
                  height: 1,
                ),
              ),
              const Text(
                'KCAL',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.muted,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color ringColor;
  final Color trackColor;
  final double strokeWidth;

  _RingPainter({
    required this.progress,
    required this.ringColor,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    // Track
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    // Progress arc
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2, // start from top
        2 * math.pi * progress,
        false,
        Paint()
          ..color = ringColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.ringColor != ringColor;
}
