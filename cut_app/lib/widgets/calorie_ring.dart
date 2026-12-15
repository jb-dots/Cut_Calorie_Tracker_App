// lib/widgets/calorie_ring.dart

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/format.dart';

/// Shows the calories left for the day, or how far over the target it is.
class CalorieRing extends StatelessWidget {
  final int consumed;
  final int target;
  final double size;

  const CalorieRing({
    super.key,
    required this.consumed,
    required this.target,
    this.size = 148,
  });

  @override
  Widget build(BuildContext context) {
    final remaining = target - consumed;
    final isOver = remaining < 0;

    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: (consumed / target).clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
        builder: (_, progress, child) => CustomPaint(
          painter: _RingPainter(
            progress: progress,
            ringColor: isOver ? AppColors.danger : AppColors.accent,
          ),
          child: child,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              formatWhole(remaining.abs()),
              style: TextStyle(
                fontFamily: 'BebasNeue',
                fontSize: 44,
                color: isOver ? AppColors.danger : AppColors.text,
                height: 1,
              ),
            ),
            Text(
              isOver ? 'KCAL OVER' : 'KCAL LEFT',
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.muted,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  static const _strokeWidth = 10.0;

  final double progress;
  final Color ringColor;

  _RingPainter({required this.progress, required this.ringColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.width - _strokeWidth) / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, paint..color = AppColors.border);
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2, // start from top
        2 * math.pi * progress,
        false,
        paint..color = ringColor,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.ringColor != ringColor;
}
