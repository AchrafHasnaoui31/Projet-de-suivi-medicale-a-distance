import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/const/dashboard_metrics.dart';
import 'package:smarthealth/const/health_thresholds.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/utils/app_navigation.dart';
import 'package:smarthealth/utils/measurement_patient_id.dart';

class MetricDetailScreen extends StatefulWidget {
  const MetricDetailScreen({super.key, required this.metricId});

  final DashboardMetricId metricId;

  @override
  State<MetricDetailScreen> createState() => _MetricDetailScreenState();
}

class _MetricDetailScreenState extends State<MetricDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  DashboardMetricConfig get _cfg =>
      DashboardMetricConfig.byId(widget.metricId)!;

  DateTime _windowStart() {
    final n = DateTime.now();
    switch (_tabController.index) {
      case 0:
        return DateTime(n.year, n.month, n.day);
      case 1:
        return n.subtract(const Duration(days: 7));
      default:
        return n.subtract(const Duration(days: 30));
    }
  }

  DateTime? _parseTime(Map<String, dynamic> m) {
    final ts = m['timestamp'];
    if (ts is Timestamp) return ts.toDate();
    final d = m['date']?.toString();
    final t = m['time']?.toString() ?? '00:00';
    if (d == null) return null;
    try {
      final date = DateTime.parse(d);
      final parts = t.split(':');
      final h = int.tryParse(parts.isNotEmpty ? parts[0] : '0') ?? 0;
      final min = int.tryParse(parts.length > 1 ? parts[1].split(' ').first : '0') ?? 0;
      return DateTime(date.year, date.month, date.day, h, min);
    } catch (_) {
      return null;
    }
  }

  double? _reading(Map<String, dynamic> m) {
    final r = m['reading'];
    if (r == null) return null;
    if (r is num) return r.toDouble();
    return double.tryParse(r.toString());
  }

  @override
  Widget build(BuildContext context) {
    final cfg = _cfg;
    final up = context.watch<UserProvider>();
    final pid = measurementPatientId(up.loginUser);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (d, r) {
        if (d) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: AppColors.textWhite),
            onPressed: () => AppNavigation.popOrHome(context),
          ),
          title: Row(
            children: [
              Icon(cfg.icon, color: AppColors.textWhite, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  cfg.shortTitle,
                  style: AppStyles.heading3.copyWith(color: AppColors.textWhite),
                ),
              ),
            ],
          ),
          bottom: TabBar(
            controller: _tabController,
            labelColor: AppColors.textWhite,
            unselectedLabelColor: AppColors.textWhite.withValues(alpha: 0.65),
            indicatorColor: AppColors.textWhite,
            tabs: const [
              Tab(text: 'Today'),
              Tab(text: 'Week'),
              Tab(text: 'Month'),
            ],
          ),
        ),
        body: pid.isEmpty
            ? Center(
                child: Text(
                  'Profile not ready',
                  style: AppStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                ),
              )
            : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('measurements')
                    .where('patientId', isEqualTo: pid)
                    .limit(600)
                    .snapshots(),
                builder: (context, snap) {
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final start = _windowStart();
                  final pts = <Map<String, dynamic>>[];
                  for (final d in snap.data!.docs) {
                    final m = d.data();
                    if (m['type']?.toString() != cfg.firestoreType) continue;
                    final t = _parseTime(m);
                    final v = _reading(m);
                    if (t == null || v == null) continue;
                    if (t.isBefore(start)) continue;
                    pts.add({...m, '_t': t, '_v': v});
                  }
                  pts.sort((a, b) => (a['_t'] as DateTime).compareTo(b['_t'] as DateTime));
                  final values = pts.map((e) => e['_v'] as double).toList();

                  double minV = 0, maxV = 1, avg = 0, variance = 0;
                  if (values.isNotEmpty) {
                    minV = values.reduce(math.min);
                    maxV = values.reduce(math.max);
                    avg = values.reduce((a, b) => a + b) / values.length;
                    final mean = avg;
                    variance = values.isEmpty
                        ? 0
                        : values
                                .map((x) => (x - mean) * (x - mean))
                                .reduce((a, b) => a + b) /
                            values.length;
                  }
                  final std = math.sqrt(variance);

                  HealthStatusLevel st = HealthStatusLevel.normal;
                  if (pts.isNotEmpty) {
                    final last = pts.last;
                    final v = _reading(last);
                    final u = last['unit']?.toString();
                    if (v != null) {
                      switch (widget.metricId) {
                        case DashboardMetricId.heartRate:
                          st = HealthThresholds.statusForHeartRate(v);
                          break;
                        case DashboardMetricId.spo2:
                          st = HealthThresholds.statusForSpo2(v);
                          break;
                        case DashboardMetricId.temperature:
                          st = HealthThresholds.statusForTemperature(v, u);
                          break;
                        case DashboardMetricId.breathing:
                          st = HealthThresholds.statusForBreathing(v);
                          break;
                        default:
                          st = HealthStatusLevel.normal;
                      }
                    }
                  }

                  final colors = HealthThresholds.badgeColors(st);

                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (pts.isNotEmpty)
                        Text(
                          '${_fmtVal(pts.last['_v'] as double, cfg)} ${cfg.unitLabel}',
                          style: AppStyles.heading2.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: colors.bg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: colors.fg.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          HealthThresholds.statusLabel(st),
                          style: AppStyles.bodySmall.copyWith(
                            color: colors.fg,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 220,
                        child: values.length < 2
                            ? Center(
                                child: Text(
                                  'Not enough points in this range',
                                  style: AppStyles.bodyMedium.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              )
                            : LineChart(
                                LineChartData(
                                  gridData: FlGridData(
                                    show: true,
                                    drawVerticalLine: false,
                                    horizontalInterval: (maxV - minV) > 0 ? (maxV - minV) / 4 : 1,
                                  ),
                                  titlesData: FlTitlesData(
                                    leftTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        reservedSize: 36,
                                        getTitlesWidget: (v, m) => Text(
                                          v.toStringAsFixed(0),
                                          style: AppStyles.bodySmall.copyWith(
                                            fontSize: 10,
                                            color: AppColors.textTertiary,
                                          ),
                                        ),
                                      ),
                                    ),
                                    bottomTitles: AxisTitles(
                                      sideTitles: SideTitles(
                                        showTitles: true,
                                        getTitlesWidget: (v, m) {
                                          final i = v.toInt();
                                          if (i < 0 || i >= pts.length) {
                                            return const SizedBox.shrink();
                                          }
                                          final dt = pts[i]['_t'] as DateTime;
                                          return Padding(
                                            padding: const EdgeInsets.only(top: 8),
                                            child: Text(
                                              DateFormat.Md().format(dt),
                                              style: AppStyles.bodySmall.copyWith(
                                                fontSize: 10,
                                                color: AppColors.textTertiary,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                    rightTitles: const AxisTitles(
                                        sideTitles: SideTitles(showTitles: false)),
                                    topTitles: const AxisTitles(
                                        sideTitles: SideTitles(showTitles: false)),
                                  ),
                                  borderData: FlBorderData(
                                    show: true,
                                    border: Border.all(
                                      color: AppColors.border.withValues(alpha: 0.5),
                                    ),
                                  ),
                                  lineBarsData: [
                                    LineChartBarData(
                                      spots: [
                                        for (var i = 0; i < values.length; i++)
                                          FlSpot(i.toDouble(), values[i]),
                                      ],
                                      isCurved: true,
                                      color: AppColors.primary,
                                      barWidth: 3,
                                      belowBarData: BarAreaData(
                                        show: true,
                                        color: AppColors.primary.withValues(alpha: 0.1),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                      const SizedBox(height: 20),
                      _statsRow(minV, maxV, avg, std, cfg),
                      const SizedBox(height: 24),
                      Text(
                        'History',
                        style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 8),
                      ...pts.reversed.take(24).map((row) {
                        final t = row['_t'] as DateTime;
                        final v = row['_v'] as double;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.circle, size: 10, color: AppColors.primary),
                          title: Text(
                            DateFormat.yMMMd().add_jm().format(t),
                            style: AppStyles.bodyMedium,
                          ),
                          trailing: Text(
                            _fmtVal(v, cfg),
                            style: AppStyles.bodyLarge.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        );
                      }),
                    ],
                  );
                },
              ),
      ),
    );
  }

  String _fmtVal(double v, DashboardMetricConfig cfg) {
    if (cfg.id == DashboardMetricId.temperature) {
      return v.toStringAsFixed(1);
    }
    if (cfg.id == DashboardMetricId.steps || cfg.id == DashboardMetricId.hydration) {
      return v.round().toString();
    }
    return v.toStringAsFixed(1);
  }

  Widget _statsRow(
    double minV,
    double maxV,
    double avg,
    double std,
    DashboardMetricConfig cfg,
  ) {
    String f(double x) => _fmtVal(x, cfg);
    return Row(
      children: [
        Expanded(child: _statCell('Min', f(minV))),
        Expanded(child: _statCell('Max', f(maxV))),
        Expanded(child: _statCell('Avg', f(avg))),
        Expanded(child: _statCell('σ', std.toStringAsFixed(1))),
      ],
    );
  }

  Widget _statCell(String k, String v) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        boxShadow: AppStyles.cardShadow,
      ),
      child: Column(
        children: [
          Text(k, style: AppStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Text(v, style: AppStyles.bodyMedium.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
