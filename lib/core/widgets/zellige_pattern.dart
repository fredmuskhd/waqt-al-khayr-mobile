import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Motif de zellige (étoiles à 8 branches), à placer en fond d'un écran.
class ZelligePattern extends StatelessWidget {
  const ZelligePattern({
    super.key,
    this.color = AppColors.gold,
    this.opacity = 0.14,
    this.cell = 56,
  });

  final Color color;
  final double opacity;
  final double cell;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        painter: _ZelligePainter(color.withValues(alpha: opacity), cell),
        size: Size.infinite,
      ),
    );
  }
}

class _ZelligePainter extends CustomPainter {
  _ZelligePainter(this.color, this.cell);

  final Color color;
  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final radius = cell * 0.4;
    for (double y = 0; y < size.height + cell; y += cell) {
      for (double x = 0; x < size.width + cell; x += cell) {
        _drawStar(canvas, Offset(x, y), radius, paint);
      }
    }
  }

  void _drawStar(Canvas canvas, Offset center, double radius, Paint paint) {
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final r = i.isEven ? radius : radius * 0.68;
      final angle = math.pi / 8 * i - math.pi / 2;
      final point = center + Offset(math.cos(angle) * r, math.sin(angle) * r);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ZelligePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.cell != cell;
}