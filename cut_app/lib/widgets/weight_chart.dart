import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../services/weekly_progress.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart';

/// Body weight over time as a line. [points] are oldest first.
class WeightChart extends StatelessWidget {
  final List<WeighIn> points;

  const WeightChart({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: points.isEmpty
          ? 'Weight chart, no weigh-ins'
          : 'Weight chart, ${points.length} weigh-ins, latest '
              '${formatAmount(points.last.kg)} kg',
      child: SizedBox(
        height: 190,
        width: double.infinity,
        child: CustomPaint(painter: _ChartPainter(points)),
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  final List<WeighIn> points;

  _ChartPainter(this.points);

  static const _left = 44.0;
  static const _right = 10.0;
  static const _top = 10.0;
  static const _bottom = 24.0;

  void _label(Canvas canvas, String text, Offset at,
      {TextAlign align = TextAlign.left}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: const TextStyle(
          fontFamily: 'DMSans',
          color: AppColors.muted,
          fontSize: 10,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dx = switch (align) {
      TextAlign.right => at.dx - painter.width,
      TextAlign.center => at.dx - painter.width / 2,
      _ => at.dx,
    };
    painter.paint(canvas, Offset(dx, at.dy - painter.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    final plot =
        Rect.fromLTRB(_left, _top, size.width - _right, size.height - _bottom);
    final lo = points.map((p) => p.kg).reduce(min);
    final hi = points.map((p) => p.kg).reduce(max);
    // A little room above and below, and some height even for a flat line.
    final pad = max(0.5, (hi - lo) * 0.15);
    final minY = lo - pad;
    final maxY = hi + pad;

    final grid = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (var i = 0; i < 3; i++) {
      final y = plot.top + plot.height * i / 2;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      final value = maxY - (maxY - minY) * i / 2;
      _label(canvas, formatAmount((value * 10).round() / 10),
          Offset(plot.left - 6, y),
          align: TextAlign.right);
    }

    final first = points.first.date;
    final span = points.last.date.difference(first).inDays;
    Offset at(WeighIn p) {
      final x = span == 0
          ? plot.center.dx
          : plot.left + plot.width * p.date.difference(first).inDays / span;
      final y = plot.bottom - plot.height * (p.kg - minY) / (maxY - minY);
      return Offset(x, y);
    }

    final line = Paint()
      ..color = AppColors.accent
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final o = at(points[i]);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(path, line);

    final dot = Paint()..color = AppColors.accent;
    for (var i = 0; i < points.length; i++) {
      final last = i == points.length - 1;
      canvas.drawCircle(at(points[i]), last ? 5 : 3, dot);
    }

    final format = DateFormat.MMMd();
    final y = size.height - _bottom / 2 + 2;
    if (span == 0) {
      _label(canvas, format.format(first), Offset(plot.center.dx, y),
          align: TextAlign.center);
    } else {
      _label(canvas, format.format(first), Offset(plot.left, y));
      _label(canvas, format.format(points.last.date), Offset(plot.right, y),
          align: TextAlign.right);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) {
    if (old.points.length != points.length) return true;
    for (var i = 0; i < points.length; i++) {
      if (old.points[i].date != points[i].date ||
          old.points[i].kg != points[i].kg) {
        return true;
      }
    }
    return false;
  }
}
