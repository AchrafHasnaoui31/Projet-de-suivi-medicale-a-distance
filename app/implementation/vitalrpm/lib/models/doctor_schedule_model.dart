import 'package:cloud_firestore/cloud_firestore.dart';

/// Horaires pour un jour de la semaine (lundi = 1 … dimanche = 7, [DateTime.weekday]).
class WeeklyDaySchedule {
  const WeeklyDaySchedule({
    required this.enabled,
    required this.start,
    required this.end,
  });

  final bool enabled;
  /// "HH:mm" 24h
  final String start;
  final String end;

  static const WeeklyDaySchedule disabled = WeeklyDaySchedule(
    enabled: false,
    start: '09:00',
    end: '17:00',
  );

  Map<String, dynamic> toMap() => {
        'enabled': enabled,
        'start': start,
        'end': end,
      };

  factory WeeklyDaySchedule.fromMap(Map<String, dynamic>? m) {
    if (m == null) {
      return WeeklyDaySchedule.disabled;
    }
    return WeeklyDaySchedule(
      enabled: m['enabled'] == true,
      start: m['start']?.toString() ?? '09:00',
      end: m['end']?.toString() ?? '17:00',
    );
  }
}

/// Disponibilités du médecin (Firestore : un document par [doctorPublicId]).
class DoctorScheduleModel {
  DoctorScheduleModel({
    required this.blockedDates,
    required this.weekly,
    this.updatedAt,
  });

  /// Dates `yyyy-MM-dd` où aucun RDV n’est possible.
  final List<String> blockedDates;
  final Map<int, WeeklyDaySchedule> weekly;
  final Timestamp? updatedAt;

  static String dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Lun–Ven 9h–17h, week-end fermé.
  factory DoctorScheduleModel.defaults() {
    final w = <int, WeeklyDaySchedule>{};
    for (var day = 1; day <= 7; day++) {
      if (day >= 1 && day <= 5) {
        w[day] = const WeeklyDaySchedule(
          enabled: true,
          start: '09:00',
          end: '17:00',
        );
      } else {
        w[day] = WeeklyDaySchedule.disabled;
      }
    }
    return DoctorScheduleModel(blockedDates: [], weekly: w);
  }

  factory DoctorScheduleModel.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data() ?? {};
    final blocked = <String>[];
    final raw = d['blockedDates'];
    if (raw is List) {
      for (final e in raw) {
        final s = e?.toString().trim() ?? '';
        if (s.isNotEmpty) blocked.add(s);
      }
    }
    final weekly = <int, WeeklyDaySchedule>{};
    final wm = d['weekly'];
    if (wm is Map) {
      for (var day = 1; day <= 7; day++) {
        final key = day.toString();
        final m = wm[key];
        if (m is Map<String, dynamic>) {
          weekly[day] = WeeklyDaySchedule.fromMap(m);
        } else if (m is Map) {
          weekly[day] =
              WeeklyDaySchedule.fromMap(Map<String, dynamic>.from(m));
        }
      }
    }
    for (var day = 1; day <= 7; day++) {
      weekly.putIfAbsent(day, () => WeeklyDaySchedule.disabled);
    }
    return DoctorScheduleModel(
      blockedDates: blocked,
      weekly: weekly,
      updatedAt: d['updatedAt'] is Timestamp
          ? d['updatedAt'] as Timestamp
          : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    final wm = <String, dynamic>{};
    for (var day = 1; day <= 7; day++) {
      wm[day.toString()] = (weekly[day] ?? WeeklyDaySchedule.disabled).toMap();
    }
    return {
      'blockedDates': blockedDates,
      'weekly': wm,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  DoctorScheduleModel copyWith({
    List<String>? blockedDates,
    Map<int, WeeklyDaySchedule>? weekly,
  }) {
    return DoctorScheduleModel(
      blockedDates: blockedDates ?? List<String>.from(this.blockedDates),
      weekly: weekly ?? Map<int, WeeklyDaySchedule>.from(this.weekly),
      updatedAt: updatedAt,
    );
  }

  bool isDateBlocked(DateTime date) {
    return blockedDates.contains(dateKey(date));
  }

  bool isWeekdayEnabled(int weekday) {
    return weekly[weekday]?.enabled == true;
  }

  static int _hhmmToMinutes(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length < 2) return 0;
    final h = int.tryParse(parts[0].trim()) ?? 0;
    final m = int.tryParse(parts[1].trim()) ?? 0;
    return h * 60 + m.clamp(0, 59);
  }

  /// Le créneau [dt] (date+heure locale) est-il autorisé ?
  bool isSlotAllowed(DateTime dt) {
    if (isDateBlocked(dt)) return false;
    final day = weekly[dt.weekday];
    if (day == null || !day.enabled) return false;
    final mins = dt.hour * 60 + dt.minute;
    final a = _hhmmToMinutes(day.start);
    final b = _hhmmToMinutes(day.end);
    return mins >= a && mins <= b;
  }

  /// Jour sélectionnable pour un date picker (pas bloqué et jour ouvré configuré).
  bool isSelectableCalendarDay(DateTime d) {
    final dayOnly = DateTime(d.year, d.month, d.day);
    if (isDateBlocked(dayOnly)) return false;
    return isWeekdayEnabled(d.weekday);
  }
}
