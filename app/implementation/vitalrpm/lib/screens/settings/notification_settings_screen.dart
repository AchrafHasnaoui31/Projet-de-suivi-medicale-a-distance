import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/services/notification_preferences.dart';
import 'package:smarthealth/utils/app_navigation.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  bool _chat = true;
  bool _doctorLink = true;
  bool _doctorHealthIssues = true;
  bool _issues = true;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final chat = await NotificationPreferences.chatMessagesEnabled();
    final link = await NotificationPreferences.doctorPatientLinkEnabled();
    final doctorIssues =
        await NotificationPreferences.doctorHealthIssueApprovalsEnabled();
    final issues = await NotificationPreferences.issueAlertsEnabled();
    if (!mounted) return;
    setState(() {
      _chat = chat;
      _doctorLink = link;
      _doctorHealthIssues = doctorIssues;
      _issues = issues;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final local = AppLocalizations.of(context)!;
    final loginUser = context.watch<UserProvider>().loginUser;
    final isDoctor =
        loginUser.userType.toLowerCase().contains('doctor');

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            color: AppColors.textPrimary,
            onPressed: () => AppNavigation.popOrHome(context),
          ),
          title: Text(
            local.t('notification_screen_title') ??
                local.t('notification_settings') ??
                'Notifications',
            style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
          ),
        ),
        body: !_loaded
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    local.t('notification_screen_intro') ?? '',
                    style: AppStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  _tile(
                    title: local.t('notification_chat_title') ??
                        'Chat messages',
                    subtitle: local.t('notification_chat_desc') ?? '',
                    value: _chat,
                    onChanged: (v) async {
                      setState(() => _chat = v);
                      await NotificationPreferences.setChatMessagesEnabled(v);
                    },
                  ),
                  const SizedBox(height: 12),
                  _tile(
                    title: local.t('notification_issues_title') ??
                        'Problems & device alerts',
                    subtitle: local.t('notification_issues_desc') ??
                        'Notify when sync fails, the wearable disconnects, or data cannot be saved.',
                    value: _issues,
                    onChanged: (v) async {
                      setState(() => _issues = v);
                      await NotificationPreferences.setIssueAlertsEnabled(v);
                    },
                  ),
                  if (isDoctor) ...[
                    const SizedBox(height: 12),
                    _tile(
                      title: local.t('notification_link_title') ??
                          'Patient linking',
                      subtitle: local.t('notification_link_desc') ?? '',
                      value: _doctorLink,
                      onChanged: (v) async {
                        setState(() => _doctorLink = v);
                        await NotificationPreferences
                            .setDoctorPatientLinkEnabled(v);
                      },
                    ),
                    const SizedBox(height: 12),
                    _tile(
                      title: local.t('notification_health_issue_title') ??
                          'Health alert approvals',
                      subtitle: local.t('notification_health_issue_desc') ?? '',
                      value: _doctorHealthIssues,
                      onChanged: (v) async {
                        setState(() => _doctorHealthIssues = v);
                        await NotificationPreferences
                            .setDoctorHealthIssueApprovalsEnabled(v);
                      },
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text(
                    local.t('notification_system_hint') ?? '',
                    style: AppStyles.bodySmall.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _tile({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Material(
      color: AppColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.border),
      ),
      child: SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Text(
          title,
          style: AppStyles.bodyLarge.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: subtitle.isNotEmpty
            ? Text(
                subtitle,
                style: AppStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              )
            : null,
        value: value,
        activeThumbColor: AppColors.primary,
        onChanged: onChanged,
      ),
    );
  }
}
