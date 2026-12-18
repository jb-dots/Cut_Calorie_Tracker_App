import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Shows how an exercise moves by fading between its start and end positions
/// in a loop, like a GIF. Falls back to an icon when there are no pictures.
class ExerciseDemo extends StatefulWidget {
  final String exerciseId;
  final bool hasDemo;

  /// Shows only the start position, without animating. For small thumbnails.
  final bool still;

  /// A square of this size, for thumbnails.
  final double? size;

  /// A picture of this width, in the pictures' own 3:2 shape.
  final double? width;

  const ExerciseDemo({
    super.key,
    required this.exerciseId,
    required this.hasDemo,
    this.still = false,
    this.size,
    this.width,
  });

  @override
  State<ExerciseDemo> createState() => _ExerciseDemoState();
}

class _ExerciseDemoState extends State<ExerciseDemo> {
  Timer? _timer;
  int _frame = 0;

  @override
  void initState() {
    super.initState();
    if (widget.hasDemo && !widget.still) {
      _timer = Timer.periodic(const Duration(milliseconds: 1100), (_) {
        if (mounted) setState(() => _frame = 1 - _frame);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _asset(int frame) =>
      'assets/exercises/${widget.exerciseId}_$frame.jpg';

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final Widget content;
    if (!widget.hasDemo) {
      content = const ColoredBox(
        color: AppColors.card,
        child: Center(
          child: Icon(Icons.fitness_center, color: AppColors.faint),
        ),
      );
    } else if (widget.still) {
      content = _image(0);
    } else {
      content = AnimatedSwitcher(
        duration: const Duration(milliseconds: 450),
        child: KeyedSubtree(key: ValueKey(_frame), child: _image(_frame)),
      );
    }

    final width = widget.width;
    return ClipRRect(
      borderRadius:
          BorderRadius.circular(size == null && width == null ? 14 : 10),
      child: width != null
          ? SizedBox(width: width, height: width * 2 / 3, child: content)
          : size == null
              ? AspectRatio(aspectRatio: 3 / 2, child: content)
              : SizedBox(width: size, height: size, child: content),
    );
  }

  Widget _image(int frame) => Image.asset(
        _asset(frame),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => const ColoredBox(
          color: AppColors.card,
          child: Center(
            child: Icon(Icons.fitness_center, color: AppColors.faint),
          ),
        ),
      );
}
