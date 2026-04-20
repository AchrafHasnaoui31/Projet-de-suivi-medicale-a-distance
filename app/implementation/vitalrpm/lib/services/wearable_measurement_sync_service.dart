import 'package:cloud_firestore/cloud_firestore.dart';

/// Persists wearable / BLE snapshots to `measurements` (same schema as manual entries).
class WearableMeasurementSyncService {
  WearableMeasurementSyncService._();

  static Future<void> persistSnapshot({
    required String patientId,
    required String deviceRemoteId,
    int? heartRateBpm,
    int? steps,
    int? activeCalories,
    int? batteryPercent,
  }) async {
    if (heartRateBpm == null &&
        steps == null &&
        activeCalories == null &&
        batteryPercent == null) {
      return;
    }

    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final db = FirebaseFirestore.instance;

    Future<void> one({
      required String type,
      required String reading,
      required String unit,
    }) async {
      final ref = db.collection('measurements').doc();
      await ref.set({
        'docId': ref.id,
        'patientId': patientId,
        'type': type,
        'reading': reading,
        'unit': unit,
        'date': dateStr,
        'time': timeStr,
        'timestamp': Timestamp.now(),
        'notes': '',
        'source': 'wearable_ble',
        'deviceId': deviceRemoteId,
      });
    }

    if (heartRateBpm != null) {
      await one(type: 'Heart Rate', reading: heartRateBpm.toString(), unit: 'bpm');
    }
    if (steps != null) {
      await one(type: 'Steps', reading: steps.toString(), unit: 'steps');
    }
    if (activeCalories != null) {
      await one(
        type: 'Active Calories',
        reading: activeCalories.toString(),
        unit: 'kcal',
      );
    }
    if (batteryPercent != null) {
      await one(
        type: 'Battery Level',
        reading: batteryPercent.toString(),
        unit: '%',
      );
    }
  }
}
