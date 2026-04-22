import 'dart:async';

import 'package:animated_bottom_navigation_bar/animated_bottom_navigation_bar.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:provider/provider.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/models/user_model.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/screens/doctor/add_patients_screen.dart';
import 'package:smarthealth/screens/doctor/doctor_home.dart';
import 'package:smarthealth/screens/doctor/patient_discovery_screen.dart';
import 'package:smarthealth/screens/patient/patient_goals_screen.dart';
import 'package:smarthealth/screens/patient/patient_health_charts_screen.dart';
import 'package:smarthealth/screens/patient/measurement/add_measurement_screen.dart';
import 'package:smarthealth/screens/patient/patient_home.dart';
import 'package:smarthealth/screens/chat/conversations_screen.dart';
import 'package:smarthealth/screens/settings_screen.dart';
import 'package:smarthealth/services/messaging_service.dart';
import 'package:smarthealth/services/wearable_session_service.dart';
import 'package:smarthealth/utils/measurement_patient_id.dart';

class CustomBottomNavigationBar extends StatefulWidget {
  const CustomBottomNavigationBar({Key? key, this.currentPage})
      : super(key: key);

  final int? currentPage;

  @override
  CustomBottomNavigationBarState createState() =>
      CustomBottomNavigationBarState();
}

class CustomBottomNavigationBarState extends State<CustomBottomNavigationBar> {
  late UserProvider userProvider;

  late UserModel loginUser;

  @override
  void initState() {
    userProvider = context.read<UserProvider>();
    loginUser = userProvider.loginUser;
    loadData();
    if (loginUser.userType.trim().toLowerCase() == 'patient') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final id = measurementPatientId(context.read<UserProvider>().loginUser);
        if (id.isEmpty) return;
        unawaited(
          context.read<WearableSessionService>().start(
                profileDocId: id,
                patientId: id,
              ),
        );
      });
    }
    super.initState();
  }

  late final List<IconData> iconList;

  loadData() {
    if (loginUser.userType.trim().toLowerCase() == 'doctor') {
      iconList = <IconData>[
        Icons.home_outlined,
        Icons.people_alt_outlined,
        Icons.search_rounded,
        Icons.message_outlined,
        Icons.settings_outlined,
      ];
    } else {
      iconList = <IconData>[
        Icons.home_outlined,
        Icons.insights_outlined,
        Icons.flag_outlined,
        Icons.message_outlined,
        Icons.settings_outlined,
      ];
    }
  }

  /// Doctor tabs: 0 Home, 1 Patients, 2 Search, 3 Messages, 4 Settings.
  void _navigateDoctor(int index) {
    if (widget.currentPage == index) {
      return;
    }
    switch (index) {
      case 0:
        Navigator.pushReplacement(
          context,
          CupertinoPageRoute(
            builder: (_) => const DoctorHomeDashboard(),
          ),
        );
        break;
      case 1:
        Navigator.pushReplacement(
          context,
          CupertinoPageRoute(
            builder: (_) => const AddPatientsScreen(),
          ),
        );
        break;
      case 2:
        Navigator.pushReplacement(
          context,
          CupertinoPageRoute(
            builder: (_) => const PatientDiscoveryScreen(),
          ),
        );
        break;
      case 3:
        Navigator.pushReplacement(
          context,
          CupertinoPageRoute(
            builder: (_) => const ConversationsScreen(),
          ),
        );
        break;
      case 4:
        Navigator.pushReplacement(
          context,
          CupertinoPageRoute(
            builder: (_) => const SettingsScreen(),
          ),
        );
        break;
    }
  }

  /// Patient tabs: 0 Home, 1 Health trends, 2 Goals, 3 Messages, 4 Settings (5 icons).
  void _navigatePatient(int index) {
    if (widget.currentPage == index) {
      return;
    }
    switch (index) {
      case 0:
        Navigator.pushReplacement(
          context,
          CupertinoPageRoute(
            builder: (_) => const PatientHomeDashboard(),
          ),
        );
        break;
      case 1:
        Navigator.pushReplacement(
          context,
          CupertinoPageRoute(
            builder: (_) => const PatientHealthChartsScreen(),
          ),
        );
        break;
      case 2:
        Navigator.pushReplacement(
          context,
          CupertinoPageRoute(
            builder: (_) => const PatientGoalsScreen(),
          ),
        );
        break;
      case 3:
        Navigator.pushReplacement(
          context,
          CupertinoPageRoute(
            builder: (_) => const ConversationsScreen(),
          ),
        );
        break;
      case 4:
        Navigator.pushReplacement(
          context,
          CupertinoPageRoute(
            builder: (_) => const SettingsScreen(),
          ),
        );
        break;
    }
  }

  int get _messagesTabIndex {
    if (loginUser.userType.trim().toLowerCase() == 'doctor') return 3;
    return 3;
  }

  /// Avoid out-of-range highlights if a screen passes a stale index after nav changes.
  int get _clampedActiveIndex {
    final p = widget.currentPage ?? 0;
    if (iconList.isEmpty) return 0;
    if (p < 0) return 0;
    if (p >= iconList.length) return iconList.length - 1;
    return p;
  }

  /// Taille fixe pour tous les onglets : le [Badge] Material agrandissait la cellule et déformait la barre.
  static const double _tabSlotSize = 34;

  Widget _tabIcon(int index, bool isActive, int unread) {
    final icon = iconList[index];
    final color = isActive ? AppColors.primary : AppColors.textTertiary;
    final showDot = index == _messagesTabIndex && unread > 0;

    return SizedBox(
      width: _tabSlotSize,
      height: _tabSlotSize,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Icon(icon, size: 28, color: color),
          if (showDot)
            Positioned(
              right: -1,
              top: -2,
              child: Container(
                constraints: const BoxConstraints(minWidth: 15, minHeight: 15),
                padding: EdgeInsets.symmetric(
                  horizontal: unread > 9 ? 3 : 4,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: AppColors.error,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white, width: 1.2),
                ),
                alignment: Alignment.center,
                child: Text(
                  unread > 99 ? '99+' : '$unread',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    height: 1,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Material(
        color: Colors.transparent,
        elevation: 0,
        child: StreamBuilder<int>(
          stream: uid.isEmpty
              ? Stream.value(0)
              : MessagingService.getUnreadMessageCount(uid),
          initialData: 0,
          builder: (context, snapshot) {
            final unread = snapshot.data ?? 0;
            return DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: AppColors.border.withValues(alpha: 0.75),
                ),
                boxShadow: AppStyles.cardShadow,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: AnimatedBottomNavigationBar.builder(
                  elevation: 0,
                  backgroundColor: AppColors.surface,
                  splashColor: AppColors.primary.withValues(alpha: 0.12),
                  shadow: const Shadow(
                    color: Colors.transparent,
                    blurRadius: 0,
                    offset: Offset.zero,
                  ),
                  itemCount: iconList.length,
                  tabBuilder: (index, isActive) =>
                      _tabIcon(index, isActive, unread),
                  activeIndex: _clampedActiveIndex,
                  gapLocation: GapLocation.none,
                  notchSmoothness: NotchSmoothness.softEdge,
                  onTap: (index) {
                    if (widget.currentPage != null) {
                      if (loginUser.userType.trim().toLowerCase() ==
                          'doctor') {
                        _navigateDoctor(index);
                      } else {
                        _navigatePatient(index);
                      }
                    }
                  },
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class CustomFloatingActionButton extends StatefulWidget {
  const CustomFloatingActionButton(
      {Key? key, bool? isHome, Function()? onClicked})
      : super(key: key);

  @override
  State<CustomFloatingActionButton> createState() =>
      _CustomFloatingActionButtonState();
}

class _CustomFloatingActionButtonState
    extends State<CustomFloatingActionButton> {
  bool isHome = false;

  void Function()? onClicked;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      backgroundColor: AppColors.primary,
      onPressed: (() => {
            Navigator.push(
              context,
              CupertinoPageRoute(
                builder: (context) => const AddMeasurementScreen(),
              ),
            ).then((value) => {onClicked})
          }),
      child: const Icon(
        Icons.add,
        color: Colors.white,
        size: 30,
      ),
    );
  }
}
