/// Saved BLE wearable for a profile (Firestore doc id or user scope).
class WearableDeviceConfig {
  WearableDeviceConfig({
    required this.remoteId,
    required this.displayName,
    this.lastConnectedMillis,
  });

  final String remoteId;
  final String displayName;
  final int? lastConnectedMillis;

  Map<String, dynamic> toJson() => {
        'remoteId': remoteId,
        'displayName': displayName,
        'lastConnectedMillis': lastConnectedMillis,
      };

  factory WearableDeviceConfig.fromJson(Map<String, dynamic> json) {
    return WearableDeviceConfig(
      remoteId: json['remoteId']?.toString() ?? '',
      displayName: json['displayName']?.toString() ?? '',
      lastConnectedMillis: json['lastConnectedMillis'] is int
          ? json['lastConnectedMillis'] as int
          : int.tryParse('${json['lastConnectedMillis']}'),
    );
  }
}
