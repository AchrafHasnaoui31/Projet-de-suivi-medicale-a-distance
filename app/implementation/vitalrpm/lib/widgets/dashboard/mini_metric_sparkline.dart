import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';

/// Last 24h trend — line chart for vitals, vertical bars for steps/hydration-style counts.
class MiniMetricSparkline extends StatelessWidget {
  const MiniMetricSparkline({
    super.key,
    required this.values,
    required this.isBarStyle,
    this.color,
  });

  final List<double> values;
  final bool isBarStyle;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.primary;
    if (values.isEmpty) {
      return SizedBox(
        height: 36,
        child: Center(
          child: Text(
            '—',
            style: AppStyles.bodySmall.copyWith(color: AppColors.textTertiary),
          ),
        ),
      );
    }

    if (isBarStyle) {
      final maxV = values.reduce((a, b) => a > b ? a : b);
      final m = maxV > 0 ? maxV : 1.0;
      return SizedBox(
        height: 36,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: values.map((v) {
            final h = 6.0 + (v / m) * 28.0;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: c.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: SizedBox(height: h.clamp(4, 36)),
                ),
              ),
            );
          }).toList(),
        ),
      );
    }

    final minV = values.reduce((a, b) => a < b ? a : b);
    final maxV = values.reduce((a, b) => a > b ? a : b);
    var pad = (maxV - minV) * 0.15;
    if (pad == 0) pad = 1;
    final spots = <FlSpot>[
      for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i]),
    ];

    return SizedBox(
      height: 36,
      child: LineChart(
        LineChartData(
          minY: minV - pad,
          maxY: maxV + pad,
          gridData: const FlGridData(show: false),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          lineTouchData: const LineTouchData(enabled: false),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: c,
              barWidth: 2,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                color: c.withValues(alpha: 0.08),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
