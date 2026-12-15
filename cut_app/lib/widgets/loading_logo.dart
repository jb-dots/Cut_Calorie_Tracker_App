import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'cut_logo.dart';

/// Loading icon: the logo with a calorie ring running around it.
class LoadingLogo extends StatefulWidget {
  final double size;

  const LoadingLogo({super.key, this.size = 148});

  @override
  State<LoadingLogo> createState() => _LoadingLogoState();
}

class _LoadingLogoState extends State<LoadingLogo>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading',
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RotationTransition(
                turns: _controller,
                child: const CustomPaint(painter: _ArcPainter()),
              ),
            ),
            CutLogo(size: widget.size * 0.76),
          ],
        ),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  static const _strokeWidth = 5.0;

  const _ArcPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (size.width - _strokeWidth) / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, paint..color = AppColors.border);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi / 2,
      false,
      paint..color = AppColors.accent,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) => false;
}
