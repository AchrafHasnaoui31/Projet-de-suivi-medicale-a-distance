import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';

class HealthScoreRing extends StatelessWidget {
  const HealthScoreRing({
    super.key,
    required this.score,
    this.size = 132,
    this.stroke = 12,
    this.textColor,
    this.subtitleColor,
    this.trackColor,
    this.showSubtitle = true,
    this.scoreFontSize = 26,
  });

  final int score;
  final double size;
  final double stroke;
  final Color? textColor;
  final Color? subtitleColor;
  final Color? trackColor;
  final bool showSubtitle;
  final double scoreFontSize;

  Color _scoreColor() {
    if (score >= 71) return AppColors.statusNormal;
    if (score >= 41) return AppColors.statusWarning;
    return AppColors.statusCritical;
  }

  @override
  Widget build(BuildContext context) {
    final p = (score.clamp(0, 100)) / 100.0;
    final col = _scoreColor();
    final scoreTextColor = textColor ?? AppColors.textPrimary;
    final scoreSubtitleColor = subtitleColor ?? AppColors.textSecondary;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _RingPainter(
              progress: p,
              color: col,
              trackColor:
                  trackColor ?? AppColors.border.withValues(alpha: 0.35),
              strokeWidth: stroke,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$score',
                style: AppStyles.heading2.copyWith(
                  color: scoreTextColor,
                  fontSize: scoreFontSize,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (showSubtitle)
                Text(
                  'Health Score',
                  style: AppStyles.bodySmall.copyWith(
                    color: scoreSubtitleColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 10,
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
  _RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color color;
  final Color trackColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final bg = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final fg = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi, false, bg);
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * progress, false, fg);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
