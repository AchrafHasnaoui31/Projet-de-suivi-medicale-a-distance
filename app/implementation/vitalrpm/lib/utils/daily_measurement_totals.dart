import 'package:cloud_firestore/cloud_firestore.dart';

/// Aggregates [measurements] for "today" semantics: new local day ⇒ counts restart.
///
/// **Hydration:** every entry the same local day is **summed** (each add is incremental).
///
/// **Steps:** entries with `source == 'wearable_ble'` are **cumulative** snapshots from the
/// device — we take the **maximum** that day. All other entries (manual / legacy) are **summed**
/// so multiple adds the same day add up.
class DailyMeasurementTotals {
  DailyMeasurementTotals._();

  static const String _wearableSource = 'wearable_ble';

  /// Same calendar day in local time.
  static bool isSameLocalDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static DateTime startOfLocalDay(DateTime d) =>
      DateTime(d.year, d.month, d.day);

  /// Matches [DashboardDataService] / history screens.
  static DateTime? parseMeasurementTime(Map<String, dynamic> m) {
    final ts = m['timestamp'];
    if (ts is Timestamp) return ts.toDate();
    final d = m['date']?.toString();
    final t = m['time']?.toString() ?? '00:00';
    if (d == null || d.isEmpty) return null;
    try {
      final date = DateTime.parse(d);
      final parts = t.split(':');
      final h = int.tryParse(parts.isNotEmpty ? parts[0] : '0') ?? 0;
      final min =
          int.tryParse(parts.length > 1 ? parts[1].split(' ').first : '0') ??
              0;
      return DateTime(date.year, date.month, date.day, h, min);
    } catch (_) {
      return null;
    }
  }

  static double? _parseReading(dynamic r) {
    if (r == null) return null;
    if (r is num) return r.toDouble();
    return double.tryParse(r.toString().trim());
  }

  /// Total steps for the local calendar day of [dayAnchor] (time part ignored).
  static int sumStepsForLocalDay(
    Iterable<Map<String, dynamic>> measurements,
    DateTime dayAnchor,
  ) {
    var sumManual = 0;
    var maxWearable = 0;
    var anyWearable = false;
    final ref = startOfLocalDay(dayAnchor);

    for (final m in measurements) {
      if (m['type']?.toString() != 'Steps') continue;
      final dt = parseMeasurementTime(m);
      if (dt == null || !isSameLocalDay(dt, ref)) continue;
      final v = _parseReading(m['reading']);
      if (v == null) continue;
      final iv = v.round();
      final src = m['source']?.toString() ?? '';
      if (src == _wearableSource) {
        anyWearable = true;
        if (iv > maxWearable) maxWearable = iv;
      } else {
        sumManual += iv;
      }
    }
    return sumManual + (anyWearable ? maxWearable : 0);
  }

  /// Total hydration (ml) for the local calendar day of [dayAnchor].
  static int sumHydrationMlForLocalDay(
    Iterable<Map<String, dynamic>> measurements,
    DateTime dayAnchor,
  ) {
    var sum = 0;
    final ref = startOfLocalDay(dayAnchor);

    for (final m in measurements) {
      if (m['type']?.toString() != 'Hydration') continue;
      final dt = parseMeasurementTime(m);
      if (dt == null || !isSameLocalDay(dt, ref)) continue;
      final v = _parseReading(m['reading']);
      if (v == null) continue;
      sum += v.round();
    }
    return sum;
  }

  /// Sum of per-day step totals between [rangeStart] and [now] (inclusive local days).
  static int sumStepsAcrossLocalDays(
    Iterable<Map<String, dynamic>> measurements,
    DateTime rangeStart,
    DateTime now,
  ) {
    var total = 0;
    final start = startOfLocalDay(rangeStart);
    final end = startOfLocalDay(now);
    for (var d = start;
        !d.isAfter(end);
        d = d.add(const Duration(days: 1))) {
      total += sumStepsForLocalDay(measurements, d);
    }
    return total;
  }
}
