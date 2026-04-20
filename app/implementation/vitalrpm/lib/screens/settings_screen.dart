import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/models/user_model.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/screens/auth/auth_wrapper.dart';
import 'package:smarthealth/widgets/profile_avatar.dart';
import 'package:smarthealth/screens/change_language_screen.dart';
import 'package:smarthealth/screens/patient/enter_doctor_code_screen.dart';
import 'package:smarthealth/screens/patient/my_doctor_screen.dart';
import 'package:smarthealth/services/doctor_link_code_service.dart';
import 'package:smarthealth/screens/settings/about_screen.dart';
import 'package:smarthealth/screens/settings/edit_profile_screen.dart';
import 'package:smarthealth/screens/settings/help_support_screen.dart';
import 'package:smarthealth/screens/settings/legal_screen.dart';
import 'package:smarthealth/screens/settings/notification_settings_screen.dart';
import 'package:smarthealth/widgets/bottom_navbar_widget.dart';
import 'package:smarthealth/widgets/loading_overlay.dart';
import 'package:smarthealth/services/chat_notification_service.dart';
import 'package:smarthealth/services/doctor_health_issue_alert_service.dart';
import 'package:smarthealth/services/doctor_link_alert_service.dart';
import 'package:smarthealth/services/wearable_session_service.dart';
import 'package:smarthealth/utils/app_navigation.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  /// Uniform vertical gap between profile, each settings row, and logout.
  static const double _settingsItemGap = 16;

  late UserProvider userProvider;
  late UserModel loginUser;
  late AppLocalizations local;

  Widget _settingsGap() => const SizedBox(height: _settingsItemGap);

  @override
  void initState() {
    userProvider = context.read<UserProvider>();
    loginUser = userProvider.loginUser;
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    local = AppLocalizations.of(context)!;
    loginUser = context.watch<UserProvider>().loginUser;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      bottomNavigationBar: CustomBottomNavigationBar(
        currentPage:
            loginUser.userType.trim().toLowerCase() == 'doctor' ? 3 : 4,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              // Modern Header
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: AppColors.primaryGradient,
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 20),
                      Text(
                        local.t('user_settings')!,
                        style: AppStyles.heading2.copyWith(
                          color: AppColors.textWhite,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        local.t('settings_manage_account') ?? '',
                        style: AppStyles.bodyMedium.copyWith(
                          color: AppColors.textWhite.withValues(alpha: 0.9),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
              
              // Settings Content
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    // User Profile Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: AppStyles.cardDecoration(
                        boxShadow: AppStyles.cardShadow,
                      ),
                      child: Row(
                        children: [
                          ProfileAvatar(
                            size: 60,
                            editable: true,
                            imageUrl: loginUser.profilePhotoUrl.trim().isEmpty
                                ? null
                                : loginUser.profilePhotoUrl,
                            onPhotoPicked: (file) async {
                              final uid =
                                  FirebaseAuth.instance.currentUser?.uid ?? '';
                              if (uid.isEmpty) return;
                              final overlay = LoadingOverlay.of(context);
                              overlay.show();
                              try {
                                await userProvider.uploadProfilePhoto(
                                  uid,
                                  loginUser.documentId,
                                  file,
                                );
                                await userProvider.loadUser(uid);
                                if (mounted) {
                                  setState(() {
                                    loginUser = userProvider.loginUser;
                                  });
                                }
                              } catch (e) {
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('$e'),
                                      backgroundColor: AppColors.error,
                                    ),
                                  );
                                }
                              } finally {
                                overlay.hide();
                              }
                            },
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "${loginUser.firstName} ${loginUser.lastName}",
                                  style: AppStyles.heading4.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  loginUser.email,
                                  style: AppStyles.bodyMedium.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${local.t('settings_user_type') ?? 'Account type'}: ${loginUser.userType}',
                                  style: AppStyles.bodySmall.copyWith(
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    _settingsGap(),
                    _buildSettingsOption(
                      icon: Icons.person_outline_rounded,
                      title: local.t('settings_edit_profile_title') ??
                          'Profile & photo',
                      subtitle:
                          local.t('settings_edit_profile_subtitle') ?? '',
                      onTap: () async {
                        await Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (_) => const EditProfileScreen(),
                          ),
                        );
                        if (mounted) {
                          final uid =
                              FirebaseAuth.instance.currentUser?.uid ?? '';
                          if (uid.isNotEmpty) {
                            await userProvider.loadUser(uid);
                          }
                          setState(() {
                            loginUser = userProvider.loginUser;
                          });
                        }
                      },
                    ),
                    if (DoctorLinkCodeService.patientNeedsDoctorLink(
                        loginUser)) ...[
                      _settingsGap(),
                      _buildSettingsOption(
                        icon: Icons.link_rounded,
                        title: local.t('patient_enter_doctor_code_title') ??
                            'Doctor code',
                        subtitle: local.t('patient_link_doctor_banner_cta') ??
                            '',
                        onTap: () async {
                          final linked = await Navigator.push<bool>(
                            context,
                            CupertinoPageRoute(
                              builder: (_) => EnterDoctorCodeScreen(
                                bottomNavIndex:
                                    loginUser.userType.trim().toLowerCase() ==
                                            'doctor'
                                        ? 3
                                        : 4,
                              ),
                            ),
                          );
                          if (linked == true && mounted) {
                            final uid =
                                FirebaseAuth.instance.currentUser?.uid ??
                                    loginUser.userId;
                            if (uid.isNotEmpty) {
                              await userProvider.loadUser(uid);
                            }
                            setState(() {
                              loginUser = userProvider.loginUser;
                            });
                          }
                        },
                      ),
                    ],
                    if (DoctorLinkCodeService.patientHasLinkedDoctor(
                        loginUser)) ...[
                      _settingsGap(),
                      _buildSettingsOption(
                        icon: Icons.medical_services_outlined,
                        title: local.t('patient_my_doctor_title') ??
                            'My doctor',
                        subtitle:
                            local.t('patient_my_doctor_subtitle') ?? '',
                        onTap: () async {
                          final changed = await Navigator.push<bool>(
                            context,
                            CupertinoPageRoute(
                              builder: (_) => const MyDoctorScreen(),
                            ),
                          );
                          if (changed == true && mounted) {
                            final uid =
                                FirebaseAuth.instance.currentUser?.uid ??
                                    loginUser.userId;
                            if (uid.isNotEmpty) {
                              await userProvider.loadUser(uid);
                            }
                            setState(() {
                              loginUser = userProvider.loginUser;
                            });
                          }
                        },
                      ),
                    ],
                    _settingsGap(),
                    _buildSettingsOption(
                      icon: Icons.language,
                      title: local.t('settings_language_title') ?? 'Language',
                      subtitle:
                          local.t('settings_language_subtitle') ?? '',
                      onTap: () {
                        Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (context) => const ChangeLanguageScreen(),
                          ),
                        );
                      },
                    ),
                    _settingsGap(),
                    _buildSettingsOption(
                      icon: Icons.notifications_outlined,
                      title: local.t('settings_notifications_title') ??
                          local.t('notification_settings')!,
                      subtitle:
                          local.t('settings_notifications_subtitle') ?? '',
                      onTap: () {
                        Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (context) =>
                                const NotificationSettingsScreen(),
                          ),
                        );
                      },
                    ),
                    _settingsGap(),
                    _buildSettingsOption(
                      icon: Icons.privacy_tip_outlined,
                      title: local.t('settings_privacy_title') ?? '',
                      subtitle: local.t('settings_privacy_subtitle') ?? '',
                      onTap: () {
                        Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (context) => const LegalScreen(),
                          ),
                        );
                      },
                    ),
                    _settingsGap(),
                    _buildSettingsOption(
                      icon: Icons.help_outline,
                      title: local.t('settings_help_title') ??
                          local.t('help_and_support')!,
                      subtitle: local.t('settings_help_subtitle') ?? '',
                      onTap: () {
                        Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (context) => const HelpSupportScreen(),
                          ),
                        );
                      },
                    ),
                    _settingsGap(),
                    _buildSettingsOption(
                      icon: Icons.info_outline,
                      title: local.t('settings_about_title') ?? '',
                      subtitle: local.t('settings_about_subtitle') ?? '',
                      onTap: () {
                        Navigator.push(
                          context,
                          CupertinoPageRoute(
                            builder: (context) => const AboutScreen(),
                          ),
                        );
                      },
                    ),
                    _settingsGap(),
                    // Logout Button
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.3),
                        ),
                      ),
                      child: ListTile(
                        leading: Icon(
                          Icons.logout,
                          color: AppColors.error,
                        ),
                        title: Text(
                          local.t("log_out")!,
                          style: AppStyles.bodyLarge.copyWith(
                            color: AppColors.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onTap: () {
                          _showLogoutDialog();
                        },
                      ),
                    ),
                    _settingsGap(),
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

  Widget _buildSettingsOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: AppStyles.cardDecoration(
        boxShadow: AppStyles.cardShadow,
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        minVerticalPadding: 14,
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: AppColors.primary,
            size: 24,
          ),
        ),
        title: Text(
          title,
          style: AppStyles.bodyLarge.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: AppStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          color: AppColors.textTertiary,
          size: 16,
        ),
        onTap: onTap,
      ),
    );
  }

  void _showLogoutDialog() {
    // Capture the Settings screen context because the dialog context becomes
    // invalid once we pop it.
    final rootContext = context;
    final loc = AppLocalizations.of(rootContext)!;
    showDialog(
      context: rootContext,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            loc.t('logout_dialog_title') ?? 'Logout',
            style: AppStyles.heading4.copyWith(
              color: AppColors.textPrimary,
            ),
          ),
          content: Text(
            loc.t('logout_dialog_message') ?? '',
            style: AppStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: Text(
                loc.t('cancel')!,
                style: AppStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                // Close the dialog first.
                Navigator.of(dialogContext).pop();

                LoadingOverlay.of(rootContext).show();
                try {
                  await rootContext.read<WearableSessionService>().stop();
                  // Wait for Firebase to finish signing out.
                  await userProvider.logout();
                  ChatNotificationService.instance.stopListening();
                  DoctorLinkAlertService.instance.stopListening();
                  DoctorHealthIssueAlertService.instance.stopListening();
                } finally {
                  LoadingOverlay.of(rootContext).hide();
                }

                if (!mounted) return;
                Navigator.pushReplacement(
                  rootContext,
                  CupertinoPageRoute(
                    builder: (context) => const AuthenticationWrapper(),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                loc.t('log_out')!,
                style: AppStyles.bodyMedium.copyWith(
                  color: AppColors.textWhite,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
