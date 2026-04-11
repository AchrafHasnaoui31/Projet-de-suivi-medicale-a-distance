import 'package:flutter/material.dart';
import 'package:health/health.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/services/zepp_health_service.dart';
import 'package:smarthealth/utils/app_navigation.dart';

class IotStatusScreen extends StatefulWidget {
  const IotStatusScreen({super.key});

  @override
  State<IotStatusScreen> createState() => _IotStatusScreenState();
}

class _IotStatusScreenState extends State<IotStatusScreen> {
  final Health _health = Health();
  late Future<Map<String, String>> _statusFuture;

  @override
  void initState() {
    super.initState();
    _statusFuture = _loadStatus();
  }

  Future<Map<String, String>> _loadStatus() async {
    await _health.configure();
    final sdkStatus = await _health.getHealthConnectSdkStatus();
    final available = await _health.isHealthConnectAvailable();
    final hasPermission =
        await _health.hasPermissions([HealthDataType.HEART_RATE]) ?? false;

    String latest = 'No data';
    try {
      final bpm = await ZeppHealthService.getLatestHeartRateBpm();
      latest = '$bpm bpm';
    } catch (e) {
      latest = 'Unavailable ($e)';
    }

    return {
      'Health Connect SDK': '${sdkStatus ?? HealthConnectSdkStatus.sdkUnavailable}',
      'Health Connect Available': available ? 'Yes' : 'No',
      'Heart Rate Permission': hasPermission ? 'Granted' : 'Not granted',
      'Latest Heart Rate': latest,
    };
  }

  Future<void> _refresh() async {
    setState(() {
      _statusFuture = _loadStatus();
    });
  }

  @override
  Widget build(BuildContext context) {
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
            'IoT Status',
            style: AppStyles.heading3.copyWith(color: AppColors.textWhite),
          ),
          leading: IconButton(
            onPressed: () => AppNavigation.popOrHome(context),
            icon: Icon(Icons.arrow_back, color: AppColors.textWhite),
          ),
        ),
        body: FutureBuilder<Map<String, String>>(
          future: _statusFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Unable to load IoT status: ${snapshot.error}',
                    style: AppStyles.bodyMedium.copyWith(color: AppColors.error),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            final data = snapshot.data ?? {};
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  ...data.entries.map(
                    (entry) => Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: AppStyles.cardDecoration(
                        boxShadow: AppStyles.cardShadow,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.key,
                            style: AppStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            entry.value,
                            style: AppStyles.bodyLarge.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh Status'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
