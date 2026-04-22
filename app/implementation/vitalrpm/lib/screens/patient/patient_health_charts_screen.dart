import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/const/measurement_types.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/screens/patient/measurement/measurement_history_screen.dart';
import 'package:smarthealth/utils/app_navigation.dart';
import 'package:smarthealth/utils/measurement_patient_id.dart';
import 'package:smarthealth/widgets/bottom_navbar_widget.dart';

/// Trends from Firestore measurements (wearable + manual) with simple line charts.
class PatientHealthChartsScreen extends StatefulWidget {
  const PatientHealthChartsScreen({
    super.key,
    this.patientId,
    this.patientName,
    this.showBottomNav = true,
  });

  final String? patientId;
  final String? patientName;
  final bool showBottomNav;

  @override
  State<PatientHealthChartsScreen> createState() => _PatientHealthChartsScreenState();
}

class _PatientHealthChartsScreenState extends State<PatientHealthChartsScreen> {
  int _rangeDays = 7;
  String _metricType = 'Heart Rate';
  List<String> get _metricTypes => MeasurementTypes.measurementTypes
      .where((t) => t != 'Battery Level')
      .toList(growable: false);

  double? _parseReading(dynamic raw) {
    if (raw == null) return null;
    if (raw is Map) {
      final systolic = raw['systolic'];
      if (systolic is num) return systolic.toDouble();
      return double.tryParse(systolic?.toString().trim() ?? '');
    }
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw.toString().trim());
  }

  DateTime? _measurementDateTime(Map<String, dynamic> m) {
    final ts = m['timestamp'];
    if (ts is Timestamp) return ts.toDate();
    final d = m['date']?.toString();
    final t = m['time']?.toString() ?? '00:00';
    if (d == null || d.isEmpty) return null;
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

  String _buildFullRecap({
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    required DateTime cutoff,
  }) {
    final buffer = StringBuffer();
    buffer.writeln('Health recap (${_rangeDays} days)');
    buffer.writeln('Generated: ${DateFormat.yMMMd().add_jm().format(DateTime.now())}');
    buffer.writeln('');

    for (final metric in _metricTypes) {
      final rows = <Map<String, dynamic>>[];
      for (final d in docs) {
        final m = d.data();
        if (m['type']?.toString() != metric) continue;
        final dt = _measurementDateTime(m);
        if (dt == null || dt.isBefore(cutoff)) continue;
        final v = _parseReading(m['reading']);
        if (v == null) continue;
        rows.add({...m, '_dt': dt, '_y': v});
      }
      rows.sort((a, b) => (a['_dt'] as DateTime).compareTo(b['_dt'] as DateTime));

      if (rows.isEmpty) {
        buffer.writeln('• $metric: no data');
        continue;
      }

      final values = rows.map((e) => e['_y'] as double).toList();
      final min = values.reduce((a, b) => a < b ? a : b);
      final max = values.reduce((a, b) => a > b ? a : b);
      final avg = values.reduce((a, b) => a + b) / values.length;
      final last = rows.last;
      final lastVal = last['_y'] as double;
      final lastTime = last['_dt'] as DateTime;
      final unit = last['unit']?.toString() ?? '';
      buffer.writeln(
        '• $metric: last ${lastVal.toStringAsFixed(lastVal == lastVal.roundToDouble() ? 0 : 1)} $unit '
        '(${DateFormat.Md().add_jm().format(lastTime)}) | '
        'min ${min.toStringAsFixed(min == min.roundToDouble() ? 0 : 1)} | '
        'max ${max.toStringAsFixed(max == max.roundToDouble() ? 0 : 1)} | '
        'avg ${avg.toStringAsFixed(avg == avg.roundToDouble() ? 0 : 1)}',
      );
    }

    return buffer.toString().trimRight();
  }

  @override
  Widget build(BuildContext context) {
    final up = context.watch<UserProvider>();
    final effectiveId = (widget.patientId ?? '').trim().isNotEmpty
        ? widget.patientId!.trim()
        : measurementPatientId(up.loginUser);
    final title =
        (widget.patientName ?? '').trim().isEmpty ? 'Health trends' : 'Health trends - ${widget.patientName!.trim()}';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        bottomNavigationBar: widget.showBottomNav
            ? const CustomBottomNavigationBar(currentPage: 1)
            : null,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          title: Text(
            title,
            style: AppStyles.heading3.copyWith(color: AppColors.textWhite),
          ),
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: AppColors.textWhite),
            onPressed: () => AppNavigation.popOrHome(context),
          ),
        ),
        body: effectiveId.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Profile not ready. Open the app again after sign-in.',
                    style: AppStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance
                    .collection('measurements')
                    .where('patientId', isEqualTo: effectiveId)
                    .limit(800)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          '${snapshot.error}',
                          style: AppStyles.bodyMedium.copyWith(color: AppColors.error),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  }
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final cutoff =
                      DateTime.now().subtract(Duration(days: _rangeDays));
                  final docs = snapshot.data?.docs ?? [];
                  final filtered = <Map<String, dynamic>>[];
                  for (final d in docs) {
                    final m = d.data();
                    if (m['type']?.toString() != _metricType) continue;
                    final dt = _measurementDateTime(m);
                    if (dt == null || dt.isBefore(cutoff)) continue;
                    final y = _parseReading(m['reading']);
                    if (y == null) continue;
                    filtered.add({...m, '_dt': dt, '_y': y});
                  }
                  filtered.sort((a, b) =>
                      (a['_dt'] as DateTime).compareTo(b['_dt'] as DateTime));

                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(value: 7, label: Text('7 days')),
                            ButtonSegment(value: 30, label: Text('30 days')),
                          ],
                          selected: {_rangeDays},
                          onSelectionChanged: (s) {
                            setState(() => _rangeDays = s.first);
                          },
                        ),
                        const SizedBox(height: 16),
                        InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Metric',
                            border: OutlineInputBorder(),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _metricType,
                              items: _metricTypes
                                  .map((t) =>
                                      DropdownMenuItem(value: t, child: Text(t)))
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _metricType = v);
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          onPressed: () {
                            final recap = _buildFullRecap(
                              docs: docs,
                              cutoff: cutoff,
                            );
                            showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: AppColors.surface,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                              ),
                              builder: (ctx) => SafeArea(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Full recap',
                                        style: AppStyles.heading4.copyWith(
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxHeight: MediaQuery.of(ctx).size.height * 0.6,
                                        ),
                                        child: SingleChildScrollView(
                                          child: SelectableText(
                                            recap,
                                            style: AppStyles.bodyMedium.copyWith(
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton(
                                          onPressed: () => Navigator.pop(ctx),
                                          child: const Text('Close'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.summarize_outlined),
                          label: const Text('Generate full recap'),
                        ),
                        const SizedBox(height: 12),
                        if (filtered.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 48),
                            child: Text(
                              'No data in this range. Connect a device or add readings.',
                              style: AppStyles.bodyMedium.copyWith(
                                color: AppColors.textSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          )
                        else
                          SizedBox(
                            height: 260,
                            child: _buildChart(filtered),
                          ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => MeasurementHistoryScreen(
                                  type: _metricType,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.history),
                          label: const Text('Open full history for this metric'),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget _buildChart(List<Map<String, dynamic>> rows) {
    final spots = <FlSpot>[];
    double minY = double.infinity;
    double maxY = double.negativeInfinity;
    for (var i = 0; i < rows.length; i++) {
      final y = rows[i]['_y'] as double;
      spots.add(FlSpot(i.toDouble(), y));
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
    if (minY == maxY) {
      minY -= 1;
      maxY += 1;
    } else {
      final pad = (maxY - minY) * 0.1;
      minY -= pad;
      maxY += pad;
    }

    final timeFmt = DateFormat.Md();

    return LineChart(
      LineChartData(
        minY: minY,
        maxY: maxY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: (maxY - minY) > 0 ? (maxY - minY) / 4 : 1,
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 40,
              getTitlesWidget: (v, meta) => Text(
                v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1),
                style: AppStyles.bodySmall.copyWith(
                  color: AppColors.textTertiary,
                  fontSize: 10,
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: spots.length > 8 ? (spots.length / 4).ceilToDouble() : 1,
              getTitlesWidget: (v, meta) {
                final i = v.round();
                if (i < 0 || i >= rows.length) return const SizedBox.shrink();
                final dt = rows[i]['_dt'] as DateTime;
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    timeFmt.format(dt),
                    style: AppStyles.bodySmall.copyWith(
                      color: AppColors.textTertiary,
                      fontSize: 10,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        borderData: FlBorderData(
          show: true,
          border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: AppColors.primary,
            barWidth: 3,
            dotData: const FlDotData(show: true),
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.primary.withValues(alpha: 0.08),
            ),
          ),
        ],
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (touched) {
              return touched.map((t) {
                final i = t.x.toInt();
                if (i < 0 || i >= rows.length) return null;
                final dt = rows[i]['_dt'] as DateTime;
                final y = rows[i]['_y'] as double;
                return LineTooltipItem(
                  '${DateFormat.yMMMd().add_jm().format(dt)}\n${y.toStringAsFixed(y == y.roundToDouble() ? 0 : 1)}',
                  const TextStyle(color: Colors.white, fontSize: 12),
                );
              }).whereType<LineTooltipItem>().toList();
            },
          ),
        ),
      ),
    );
  }
}
