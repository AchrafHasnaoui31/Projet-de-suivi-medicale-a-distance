import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/models/wearable_device_config.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/services/miband_service.dart';
import 'package:smarthealth/services/wearable_session_service.dart';
import 'package:smarthealth/services/wearable_storage_service.dart';
import 'package:smarthealth/utils/app_navigation.dart';
import 'package:smarthealth/utils/measurement_patient_id.dart';

/// BLE hub: pair devices, connect. Measurements sync automatically every 1.5 min via
/// [WearableSessionService] (also used on Home for status + battery).
class WearableIotHubScreen extends StatefulWidget {
  const WearableIotHubScreen({super.key});

  @override
  State<WearableIotHubScreen> createState() => _WearableIotHubScreenState();
}

class _WearableIotHubScreenState extends State<WearableIotHubScreen> {
  final _authKeyController = TextEditingController();

  List<WearableDeviceConfig> _saved = [];
  List<BleScanResult> _scanResults = [];
  bool _scanning = false;
  bool _busy = false;
  bool _refreshingActivity = false;
  bool _refreshingBattery = false;

  String get _profileDocId =>
      measurementPatientId(context.read<UserProvider>().loginUser);

  @override
  void initState() {
    super.initState();
    _loadSaved();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final up = context.read<UserProvider>().loginUser;
      final id = measurementPatientId(up);
      if (id.isEmpty) return;
      unawaited(
        context.read<WearableSessionService>().start(
              profileDocId: id,
              patientId: id,
            ),
      );
    });
  }

  Future<void> _loadSaved() async {
    final list = await WearableStorageService.listDevices(_profileDocId);
    if (mounted) setState(() => _saved = list);
  }

  @override
  void dispose() {
    _authKeyController.dispose();
    super.dispose();
  }

  Future<void> _runBleScan() async {
    if (_scanning) return;
    setState(() {
      _scanning = true;
      _scanResults = [];
    });

    try {
      final found = await MiBandService.scanNearbyDevices(
        phaseTimeout: const Duration(seconds: 12),
        liveProgress: false,
        stopWhenAdvertisementFound: true,
      );
      if (mounted) setState(() => _scanResults = found);
      if (mounted && found.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'No BLE devices found. Turn on Bluetooth & Location, wake your band, bring it close.',
            ),
            backgroundColor: AppColors.statusWarning,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Scan failed: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _manualRefreshActivity() async {
    final s = context.read<WearableSessionService>();
    if (!s.isConnected || _refreshingActivity) return;
    setState(() => _refreshingActivity = true);
    try {
      await s.refreshActivitySnapshot();
    } finally {
      if (mounted) setState(() => _refreshingActivity = false);
    }
  }

  Future<void> _manualRefreshBattery() async {
    final s = context.read<WearableSessionService>();
    if (!s.isConnected || _refreshingBattery) return;
    setState(() => _refreshingBattery = true);
    try {
      await s.refreshBatterySnapshot();
    } finally {
      if (mounted) setState(() => _refreshingBattery = false);
    }
  }

  Future<void> _showAuthDialog({required String title}) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Optional for Mi Band: 32 hex characters (16 bytes), '
                'same as Gadgetbridge / Python auth_key.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _authKeyController,
                decoration: const InputDecoration(
                  labelText: 'Auth key (hex)',
                  hintText: '32 hex chars',
                ),
                maxLength: 32,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  Future<void> _connectTo(BleScanResult entry) async {
    final rid = entry.device.remoteId.str;
    final stored = await WearableStorageService.getAuthKeyHex(_profileDocId, rid);
    if (stored != null && stored.length == 32) {
      _authKeyController.text = stored;
    }
    if (!mounted) return;
    await _showAuthDialog(title: 'Connect to ${entry.displayName}');
    if (!mounted) return;

    setState(() => _busy = true);
    try {
      await context.read<WearableSessionService>().connectFromScan(
            entry: entry,
            authKeyHex: _authKeyController.text.trim(),
          );
      await _loadSaved();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Connection failed: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connectSaved(WearableDeviceConfig cfg) async {
    final hex = await WearableStorageService.getAuthKeyHex(_profileDocId, cfg.remoteId);
    if (hex != null && hex.length == 32) {
      _authKeyController.text = hex;
    }
    if (!mounted) return;
    await _showAuthDialog(title: 'Connect to ${cfg.displayName}');
    if (!mounted) return;

    setState(() => _busy = true);
    try {
      await context.read<WearableSessionService>().connectFromSavedConfig(
            cfg: cfg,
            authKeyHex: _authKeyController.text.trim(),
          );
      await _loadSaved();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Connect failed: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _disconnect() async {
    await context.read<WearableSessionService>().disconnectUser();
    if (mounted) setState(() {});
  }

  Future<void> _removeSaved(WearableDeviceConfig cfg) async {
    await WearableStorageService.removeDevice(_profileDocId, cfg.remoteId);
    await _loadSaved();
  }

  String _discoverySubtitle(BleScanResult e) {
    switch (e.discoveryKind) {
      case BleDiscoveryKind.paired:
        return 'Source: paired with phone (may not advertise now)';
      case BleDiscoveryKind.system:
        return 'Source: system-connected profile';
      case BleDiscoveryKind.advertisement:
        return 'RSSI ${e.rssi} dBm · advertisement';
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<WearableSessionService>();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          title: Text(
            'Devices & IoT',
            style: AppStyles.heading3.copyWith(color: AppColors.textWhite),
          ),
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: AppColors.textWhite),
            onPressed: () => AppNavigation.popOrHome(context),
          ),
        ),
        body: (_busy && !session.isConnected)
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (session.isConnecting)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Connecting to your band…',
                                style: AppStyles.bodyMedium.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (session.isConnected) _buildLiveCard(context, session),
                    if (session.isConnected) const SizedBox(height: 16),
                    Text('Saved on this phone', style: AppStyles.heading4),
                    const SizedBox(height: 8),
                    if (_saved.isEmpty)
                      Text(
                        'No saved devices yet. Scan and connect to store one for this profile.',
                        style: AppStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      )
                    else
                      ..._saved.map(
                        (c) => Card(
                          child: ListTile(
                            title: Text(c.displayName),
                            subtitle: Text(c.remoteId),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.link),
                                  onPressed: _busy ? null : () => _connectSaved(c),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _removeSaved(c),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 24),
                    Text('Bluetooth', style: AppStyles.heading4),
                    const SizedBox(height: 4),
                    Text(
                      'Scan once to find devices nearby. The app reconnects automatically and syncs every 1.5 minutes.',
                      style: AppStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _scanning ? null : _runBleScan,
                      icon: _scanning
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.radar),
                      label: Text(_scanning ? 'Scanning…' : 'Scan for devices'),
                    ),
                    if (_scanning) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Listening for BLE advertisements…',
                        style: AppStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    ..._scanResults.map(
                      (e) => Card(
                        child: ListTile(
                          title: Text(e.displayName),
                          subtitle: Text(
                            '${e.device.remoteId.str}\n${_discoverySubtitle(e)}',
                          ),
                          isThreeLine: true,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: _busy ? null : () => _connectTo(e),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _authKeyController,
                      decoration: const InputDecoration(
                        labelText: 'Default auth key (hex, optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Keys are stored only on this device, per profile and band.',
                      style: AppStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildLiveCard(BuildContext context, WearableSessionService session) {
    final steps = session.lastSteps?.steps;
    final kcal = session.lastSteps?.calories;
    final meters = session.lastSteps?.meters;
    final hr = session.lastHeartRateBpm;
    final bat = session.batteryPercent;
    final connected = session.isConnected;

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              session.device?.remoteId.str ?? '',
              style: AppStyles.bodySmall.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Text(
              'Measurements (HR, steps, kcal, battery) are saved to your record every '
              '${WearableSessionService.defaultSyncInterval.inSeconds} seconds (1.5 min) while connected.',
              style: AppStyles.bodySmall.copyWith(color: AppColors.textSecondary),
            ),
            if (session.lastSyncAt != null) ...[
              const SizedBox(height: 6),
              Text(
                'Last sync: ${session.lastSyncAt}',
                style: AppStyles.bodySmall.copyWith(color: AppColors.textTertiary),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _metric('Heart rate', hr != null ? '$hr bpm' : '—'),
                ),
                Expanded(
                  child: _metric('Steps', steps != null ? '$steps' : '—'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _metric(
                    'Active kcal',
                    kcal != null ? '$kcal' : '—',
                  ),
                ),
                Expanded(
                  child: _metric(
                    'Battery',
                    bat != null ? '$bat %' : '—',
                  ),
                ),
              ],
            ),
            if (meters != null) ...[
              const SizedBox(height: 8),
              Text(
                'Distance ~ $meters m',
                style: AppStyles.bodySmall.copyWith(color: AppColors.textSecondary),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Manual refresh',
              style: AppStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: (!connected || _refreshingActivity)
                      ? null
                      : _manualRefreshActivity,
                  icon: _refreshingActivity
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.directions_walk),
                  label: const Text('Activity (steps & kcal)'),
                ),
                OutlinedButton.icon(
                  onPressed: (!connected || _refreshingBattery)
                      ? null
                      : _manualRefreshBattery,
                  icon: _refreshingBattery
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.battery_charging_full),
                  label: const Text('Battery'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: connected ? () => session.syncNow() : null,
              icon: const Icon(Icons.cloud_upload_outlined),
              label: const Text('Sync now'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _disconnect,
              icon: const Icon(Icons.bluetooth_disabled),
              label: const Text('Disconnect'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppStyles.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        Text(value, style: AppStyles.heading3),
      ],
    );
  }
}
