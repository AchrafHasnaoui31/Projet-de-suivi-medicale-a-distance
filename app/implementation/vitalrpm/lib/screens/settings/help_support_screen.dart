import 'package:flutter/material.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/utils/app_navigation.dart';
import 'package:url_launcher/url_launcher.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  Future<void> _emailSupport(BuildContext context, AppLocalizations local) async {
    final address = local.t('support_email_address');
    if (address == null || address.isEmpty) return;
    final subject = Uri.encodeComponent(
      local.t('help_email_subject') ?? 'SmartHealth support',
    );
    final uri = Uri.parse('mailto:$address?subject=$subject');
    if (!await canLaunchUrl(uri)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(local.t('help_email_failed') ?? 'Could not open email.'),
        ),
      );
      return;
    }
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!context.mounted) return;
    if (!launched) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(local.t('help_email_failed') ?? 'Could not open email.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final local = AppLocalizations.of(context)!;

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
            local.t('help_screen_title') ??
                local.t('help_and_support')!,
            style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              local.t('help_intro') ?? '',
              style: AppStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => _emailSupport(context, local),
              icon: const Icon(Icons.email_outlined),
              label: Text(local.t('help_contact_button') ?? 'Email support'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              local.t('support_email_address') ?? '',
              textAlign: TextAlign.center,
              style: AppStyles.bodySmall.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 32),
            Text(
              local.t('help_faq_section') ?? 'FAQ',
              style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
            ),
            const SizedBox(height: 16),
            _faq(
              local.t('help_faq_monitoring') ?? '',
              local.t('help_faq_monitoring_a') ?? '',
            ),
            const SizedBox(height: 12),
            _faq(
              local.t('help_faq_code') ?? '',
              local.t('help_faq_code_a') ?? '',
            ),
            const SizedBox(height: 12),
            _faq(
              local.t('help_faq_emergency') ?? '',
              local.t('help_faq_emergency_a') ?? '',
            ),
          ],
        ),
      ),
    );
  }

  Widget _faq(String q, String a) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              q,
              style: AppStyles.bodyLarge.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              a,
              style: AppStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
