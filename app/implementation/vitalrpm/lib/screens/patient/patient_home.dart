import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/measurement_types.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/screens/patient/measurement/add_measurement_screen.dart';
import 'package:smarthealth/screens/patient/measurement/measurement_history_screen.dart';
import 'package:smarthealth/screens/chat/chat_screen.dart';
import 'package:smarthealth/widgets/bottom_navbar_widget.dart';
import 'package:smarthealth/widgets/loading_overlay.dart';
import 'package:smarthealth/widgets/profile_avatar.dart';

class PatientHomeDashboard extends StatefulWidget {
  const PatientHomeDashboard({Key? key}) : super(key: key);

  @override
  // ignore: library_private_types_in_public_api
  _PatientHomeDashboardState createState() => _PatientHomeDashboardState();
}

class _PatientHomeDashboardState extends State<PatientHomeDashboard> {
  late AppLocalizations local;
  double screenWidth = 0;

  List<Map<String, dynamic>> measurementList = [];

  late UserProvider userProvider;
  @override
  initState() {
    userProvider = context.read<UserProvider>();
    // Évite l’état « chargement » vide si l’overlay ne se ferme pas tout de suite.
    measurementList = List<Map<String, dynamic>>.generate(
      MeasurementTypes.measurementTypes.length,
      (i) => {
        'type': MeasurementTypes.measurementTypes[i],
        'lastReading': 'Last Reading - N/A',
      },
    );
    Future.delayed(const Duration(seconds: 0), () {
      initialize();
    });
    super.initState();
  }

  Future<void> initialize() async {
    final LoadingOverlay overlay = LoadingOverlay.of(context);
    overlay.show();
    try {
      measurementList = await getLastMeasurements().timeout(
        const Duration(seconds: 45),
        onTimeout: () => List<Map<String, dynamic>>.generate(
          MeasurementTypes.measurementTypes.length,
          (i) => {
            'type': MeasurementTypes.measurementTypes[i],
            'lastReading': 'Last Reading - N/A',
          },
        ),
      );
    } catch (e, st) {
      assert(() {
        debugPrint('PatientHome: getLastMeasurements failed: $e\n$st');
        return true;
      }());
      measurementList = List<Map<String, dynamic>>.generate(
        MeasurementTypes.measurementTypes.length,
        (i) => {
          'type': MeasurementTypes.measurementTypes[i],
          'lastReading': 'Last Reading - N/A',
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Impossible de charger toutes les mesures. Vérifiez la connexion, '
              'les règles Firestore et les index pour la collection « measurements ».',
            ),
            duration: Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        overlay.hide();
        setState(() {});
      }
    }
  }

  /// Un seul aller-retour Firestore + tri en mémoire (évite les index composites
  /// lourds patientId+type+date+time et les blocages si l’index manque).
  Future<List<Map<String, dynamic>>> getLastMeasurements() async {
    final db = FirebaseFirestore.instance;
    final measurementsRef = db.collection('measurements');
    final measurementTypes = MeasurementTypes.measurementTypes;
    var patientId = userProvider.loginUser.documentId.trim();
    if (patientId.isEmpty) {
      patientId = userProvider.loginUser.userId.trim();
    }
    if (patientId.isEmpty) {
      return List<Map<String, dynamic>>.generate(
        measurementTypes.length,
        (i) => {
          'type': measurementTypes[i],
          'lastReading': 'Last Reading - N/A',
        },
      );
    }

    QuerySnapshot<Map<String, dynamic>> snap;
    try {
      snap = await measurementsRef
          .where('patientId', isEqualTo: patientId)
          .orderBy('timestamp', descending: true)
          .limit(200)
          .get();
    } catch (e, st) {
      assert(() {
        debugPrint('PatientHome: orderBy+timestamp failed, fallback: $e\n$st');
        return true;
      }());
      snap = await measurementsRef
          .where('patientId', isEqualTo: patientId)
          .limit(200)
          .get();
    }

    final docs = snap.docs.toList()
      ..sort((a, b) {
        final ta = a.data()['timestamp'];
        final tb = b.data()['timestamp'];
        if (ta is Timestamp && tb is Timestamp) {
          return tb.compareTo(ta);
        }
        return 0;
      });

    final byType = <String, Map<String, dynamic>>{};
    for (final doc in docs) {
      final raw = doc.data();
      final type = raw['type']?.toString() ?? '';
      if (type.isEmpty || byType.containsKey(type)) continue;
      byType[type] = Map<String, dynamic>.from(raw);
    }

    final lastMeasurements = <Map<String, dynamic>>[];
    for (final type in measurementTypes) {
      final data = byType[type];
      if (data == null) {
        lastMeasurements.add({'type': type, 'lastReading': 'Last Reading - N/A'});
        continue;
      }
      final lastMeasurement = Map<String, dynamic>.from(data);
      lastMeasurement['type'] = lastMeasurement['type']?.toString() ?? type;
      try {
        final date = DateTime.parse(lastMeasurement['date'].toString());
        final timeRaw = lastMeasurement['time'].toString();
        final parts = timeRaw.split(':');
        final h = int.tryParse(parts.isNotEmpty ? parts[0] : '0') ?? 0;
        final m =
            int.tryParse(parts.length > 1 ? parts[1].split(' ').first : '0') ??
                0;
        final timestamp = DateTime(date.year, date.month, date.day, h, m);
        final diff = DateTime.now().difference(timestamp);
        final duration = Duration(seconds: diff.inSeconds);
        lastMeasurement['lastReading'] =
            'Last Reading - ${_getTimeAgo(duration)} ago';
      } catch (_) {
        lastMeasurement['lastReading'] = 'Last Reading - N/A';
      }
      lastMeasurements.add(lastMeasurement);
    }
    return lastMeasurements;
  }

  String _getTimeAgo(Duration duration) {
    if (duration.inSeconds < 60) {
      return '${duration.inSeconds} seconds';
    } else if (duration.inMinutes < 60) {
      return '${duration.inMinutes} minutes';
    } else if (duration.inHours < 24) {
      return '${duration.inHours} hours';
    } else if (duration.inDays < 30) {
      return '${duration.inDays} days';
    }
    return '${duration.inDays} days';
  }

  Future<void> _openChatWithDoctor() async {
    final doctorRef = (userProvider.loginUser.doctor ?? '').trim();
    if (doctorRef.isEmpty || doctorRef == 'N/A') {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Aucun médecin assigné. Votre médecin doit vous ajouter à sa liste.'),
        ),
      );
      return;
    }

    final q = await FirebaseFirestore.instance
        .collection('usermaster')
        .where('doctorId', isEqualTo: doctorRef)
        .limit(1)
        .get();

    if (!mounted) return;
    if (q.docs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Médecin introuvable. Réessayez plus tard.'),
        ),
      );
      return;
    }

    final data = q.docs.first.data();
    final uid = data['userId'] as String?;
    final name =
        '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}'.trim();
    if (uid == null || uid.isEmpty) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ChatScreen(
          receiverId: uid,
          receiverName: name.isEmpty ? 'Médecin' : 'Dr. $name',
        ),
      ),
    );
  }

  Widget _buildQuickStatCard({
    required IconData icon,
    required String title,
    required String value,
    required String unit,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.textWhite.withOpacity(0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.textWhite.withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: AppColors.textWhite,
            size: 20,
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: AppStyles.bodySmall.copyWith(
              color: AppColors.textWhite.withOpacity(0.8),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value,
                style: AppStyles.heading3.copyWith(
                  color: AppColors.textWhite,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                unit,
                style: AppStyles.bodySmall.copyWith(
                  color: AppColors.textWhite.withOpacity(0.8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMeasurementCard(String type, Map<String, dynamic> item, AppLocalizations local) {
    IconData getIconForType(String type) {
      switch (type) {
        case "Body Temperature":
          return Icons.thermostat;
        case "Heart Rate":
          return Icons.favorite;
        case "Respiratory Rate":
          return Icons.air;
        case "Blood Oxygen Saturation":
          return Icons.opacity;
        case "Blood Pressure":
          return Icons.monitor_heart;
        default:
          return Icons.medical_services;
      }
    }

    Color getColorForType(String type) {
      switch (type) {
        case "Body Temperature":
          return AppColors.statusWarning;
        case "Heart Rate":
          return AppColors.statusNormal;
        case "Respiratory Rate":
          return AppColors.info;
        case "Blood Oxygen Saturation":
          return AppColors.primary;
        case "Blood Pressure":
          return AppColors.statusHigh;
        default:
          return AppColors.textSecondary;
      }
    }

    final icon = getIconForType(type);
    final color = getColorForType(type);
    final hasData = item.containsKey('reading') && item['reading'] != null;
    final lastReading = item['lastReading'] ?? 'Last Reading - N/A';

    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          CupertinoPageRoute(
            builder: (context) => MeasurementHistoryScreen(
              type: type.toString(),
            ),
          ),
        ).then((value) => {initialize()});
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                icon,
                color: color,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    type,
                    style: AppStyles.heading4.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (hasData)
                    Text(
                      '${item['reading']} ${item['unit'] ?? ''}',
                      style: AppStyles.bodyLarge.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    lastReading,
                    style: AppStyles.bodySmall.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.arrow_forward_ios,
                color: AppColors.textTertiary,
                size: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    local = AppLocalizations.of(context)!;
    screenWidth = MediaQuery.of(context).size.width;

    return WillPopScope(
      onWillPop: () async {
        final shouldExit = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Quitter l’application ?'),
                content: const Text(
                    'Voulez-vous fermer SmartHealth ? Votre session restera connectée.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Annuler'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Quitter'),
                  ),
                ],
              ),
            ) ??
            false;
        if (shouldExit) {
          await SystemNavigator.pop();
        }
        return false;
      },
      child: Scaffold(
        extendBody: true,
        backgroundColor: AppColors.scaffoldBackground,
        bottomNavigationBar: const CustomBottomNavigationBar(currentPage: 0),
        body: SafeArea(
          child: SingleChildScrollView(
            child: Column(
              children: [
                // Modern Header Section
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: AppColors.primaryGradient,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(24),
                      bottomRight: Radius.circular(24),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.start,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${local.t('hello')!} ${userProvider.loginUser.firstName}',
                                    style: AppStyles.bodyMedium.copyWith(
                                      color: AppColors.textWhite.withOpacity(0.9),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    local.t('how_are_you_right_now')!,
                                    style: AppStyles.heading3.copyWith(
                                      color: AppColors.textWhite,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Row(
                              children: [
                                ProfileAvatar(
                                  size: 56,
                                  editable: false,
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        
                        // Centered Add Measurement Button
                        Center(
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: AppColors.primaryGradient,
                              ),
                              borderRadius: BorderRadius.circular(30),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withOpacity(0.3),
                                  blurRadius: 12,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(30),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => const AddMeasurementScreen(),
                                    ),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 32,
                                    vertical: 16,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.add,
                                        color: AppColors.textWhite,
                                        size: 24,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Add Measurement',
                                        style: AppStyles.bodyLarge.copyWith(
                                          color: AppColors.textWhite,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        
                        const SizedBox(height: 12),
                        TextButton.icon(
                          onPressed: _openChatWithDoctor,
                          icon: Icon(
                            Icons.chat_bubble_outline,
                            color: AppColors.textWhite,
                          ),
                          label: Text(
                            'Contacter mon médecin',
                            style: AppStyles.bodyMedium.copyWith(
                              color: AppColors.textWhite,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        
                        const SizedBox(height: 12),
                        // Quick Stats Cards
                        Row(
                          children: [
                            Expanded(
                              child: _buildQuickStatCard(
                                icon: Icons.favorite,
                                title: "Heart Rate",
                                value: "72",
                                unit: "bpm",
                                color: AppColors.statusNormal,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildQuickStatCard(
                                icon: Icons.thermostat,
                                title: "Temperature",
                                value: "98.6",
                                unit: "°F",
                                color: AppColors.statusWarning,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                
                // Measurements Section
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            local.t('measurements')!,
                            style: AppStyles.heading2.copyWith(
                              color: AppColors.textPrimary,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const AddMeasurementScreen(),
                                ),
                              ).then((value) => {initialize()});
                            },
                            child: Text(
                              'Add New',
                              style: AppStyles.bodyMedium.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      
                      // Measurement Cards
                      ...measurementList.asMap().entries.map((entry) {
                        final index = entry.key;
                        final item = entry.value;
                        final type = MeasurementTypes.measurementTypes[index];
                        
                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: AppStyles.cardDecoration(
                            boxShadow: AppStyles.cardShadow,
                          ),
                          child: _buildMeasurementCard(type, item, local),
                        );
                      }).toList(),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ),
      ),
    );
  }
}
