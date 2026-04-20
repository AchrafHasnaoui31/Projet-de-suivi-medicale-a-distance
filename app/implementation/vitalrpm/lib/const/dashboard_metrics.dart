import 'package:flutter/material.dart';

/// The six primary dashboard metrics (maps to Firestore `measurements.type`).
enum DashboardMetricId {
  heartRate,
  spo2,
  temperature,
  breathing,
  steps,
  hydration,
}

class DashboardMetricConfig {
  const DashboardMetricConfig({
    required this.id,
    required this.firestoreType,
    required this.shortTitle,
    required this.unitLabel,
    required this.icon,
  });

  final DashboardMetricId id;
  final String firestoreType;
  final String shortTitle;
  final String unitLabel;
  final IconData icon;

  static const List<DashboardMetricConfig> all = [
    DashboardMetricConfig(
      id: DashboardMetricId.heartRate,
      firestoreType: 'Heart Rate',
      shortTitle: 'Heart Rate',
      unitLabel: 'BPM',
      icon: Icons.favorite_rounded,
    ),
    DashboardMetricConfig(
      id: DashboardMetricId.spo2,
      firestoreType: 'Blood Oxygen Saturation',
      shortTitle: 'SpO2',
      unitLabel: '%',
      icon: Icons.water_drop_rounded,
    ),
    DashboardMetricConfig(
      id: DashboardMetricId.temperature,
      firestoreType: 'Body Temperature',
      shortTitle: 'Temperature',
      unitLabel: '°C',
      icon: Icons.thermostat_rounded,
    ),
    DashboardMetricConfig(
      id: DashboardMetricId.breathing,
      firestoreType: 'Respiratory Rate',
      shortTitle: 'Breathing',
      unitLabel: 'br/min',
      icon: Icons.air_rounded,
    ),
    DashboardMetricConfig(
      id: DashboardMetricId.steps,
      firestoreType: 'Steps',
      shortTitle: 'Steps',
      unitLabel: 'steps',
      icon: Icons.directions_walk_rounded,
    ),
    DashboardMetricConfig(
      id: DashboardMetricId.hydration,
      firestoreType: 'Hydration',
      shortTitle: 'Hydration',
      unitLabel: 'L',
      icon: Icons.water_rounded,
    ),
  ];

  static DashboardMetricConfig? byId(DashboardMetricId id) {
    try {
      return all.firstWhere((e) => e.id == id);
    } catch (_) {
      return null;
    }
  }

  static DashboardMetricConfig? byFirestoreType(String? type) {
    if (type == null || type.isEmpty) return null;
    for (final c in all) {
      if (c.firestoreType == type) return c;
    }
    return null;
  }
}
