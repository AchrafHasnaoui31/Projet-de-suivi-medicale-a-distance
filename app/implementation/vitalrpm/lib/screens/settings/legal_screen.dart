import 'package:flutter/material.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/screens/settings/legal_localized.dart';
import 'package:smarthealth/utils/app_navigation.dart';

class LegalScreen extends StatefulWidget {
  const LegalScreen({super.key});

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final local = AppLocalizations.of(context)!;
    final lang = local.locale.languageCode;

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
            local.t('legal_screen_title') ?? 'Privacy & policies',
            style: AppStyles.heading4.copyWith(color: AppColors.textPrimary),
          ),
          bottom: TabBar(
            controller: _tabController,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            labelStyle: AppStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
            ),
            tabs: [
              Tab(text: local.t('legal_tab_privacy') ?? 'Privacy'),
              Tab(text: local.t('legal_tab_terms') ?? 'Terms'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _LegalScroll(text: LegalLocalized.privacyPolicy(lang)),
            _LegalScroll(text: LegalLocalized.termsOfService(lang)),
          ],
        ),
      ),
    );
  }
}

class _LegalScroll extends StatelessWidget {
  const _LegalScroll({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      child: Text(
        text.trim(),
        style: AppStyles.bodyMedium.copyWith(
          color: AppColors.textPrimary,
          height: 1.55,
        ),
      ),
    );
  }
}
