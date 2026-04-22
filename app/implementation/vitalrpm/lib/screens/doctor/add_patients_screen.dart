import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/models/user_model.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/screens/doctor/view_patient_details.dart';
import 'package:smarthealth/widgets/bottom_navbar_widget.dart';
import 'package:smarthealth/utils/app_navigation.dart';

class AddPatientsScreen extends StatefulWidget {
  const AddPatientsScreen({super.key});

  @override
  State<AddPatientsScreen> createState() => _AddPatientsScreenState();
}

class _AddPatientsScreenState extends State<AddPatientsScreen> {
  final TextEditingController _followedSearchController =
      TextEditingController();
  late UserProvider userProvider;
  late UserModel loginUser;
  late AppLocalizations local;
  @override
  void initState() {
    userProvider = context.read<UserProvider>();
    loginUser = userProvider.loginUser;
    super.initState();
  }

  @override
  void dispose() {
    _followedSearchController.dispose();
    super.dispose();
  }

  Widget _patientCard({
    required BuildContext context,
    required Map<String, dynamic> data,
    VoidCallback? onTap,
    required Widget trailing,
  }) {
    final name = '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}'.trim();
    final email = (data['emailAddress'] ?? data['email'] ?? '').toString();
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      decoration: AppStyles.cardDecoration(
        borderRadius: AppStyles.radiusMedium,
        boxShadow: AppStyles.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppStyles.radiusMedium),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                  child: Icon(
                    Icons.person_outline_rounded,
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name.isEmpty ? (local.t('patient') ?? 'Patient') : name,
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (email.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    local = AppLocalizations.of(context)!;
    var screenWidth = MediaQuery.of(context).size.width;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
      bottomNavigationBar: const CustomBottomNavigationBar(currentPage: 1),
      body: SafeArea(
          child: SingleChildScrollView(
            child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: AppColors.primaryGradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            height: 116,
            width: screenWidth,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    local.t('add_patients')!,
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 25,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Text(
              local.t('doctor_patients_count') ?? 'Patients suivis',
              style: AppStyles.heading4.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: TextField(
              controller: _followedSearchController,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: local.t('doctor_search_patients_hint') ??
                    'Rechercher parmi les patients suivis',
                filled: true,
                fillColor: AppColors.surface,
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: AppColors.textSecondary,
                ),
                suffixIcon: _followedSearchController.text.trim().isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _followedSearchController.clear();
                          setState(() {});
                        },
                        icon: Icon(
                          Icons.clear_rounded,
                          color: AppColors.textTertiary,
                        ),
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.primary, width: 1.4),
                ),
              ),
            ),
          ),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('usermaster')
                .where('usertype', isEqualTo: 'Patient')
                .where('doctor', isEqualTo: loginUser.doctorId)
                .snapshots(),
            builder: (context, snapshot) {
              final followed = (snapshot.data?.docs ?? []).toList()
                ..sort((a, b) {
                  final an =
                      '${a.data()['firstName'] ?? ''} ${a.data()['lastName'] ?? ''}'.trim().toLowerCase();
                  final bn =
                      '${b.data()['firstName'] ?? ''} ${b.data()['lastName'] ?? ''}'.trim().toLowerCase();
                  return an.compareTo(bn);
                });
              final q = _followedSearchController.text.trim().toLowerCase();
              final filtered = q.isEmpty
                  ? followed
                  : followed.where((doc) {
                      final data = doc.data();
                      final name =
                          '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}'
                              .trim()
                              .toLowerCase();
                      final email = (data['emailAddress'] ?? data['email'] ?? '')
                          .toString()
                          .toLowerCase();
                      return name.contains(q) || email.contains(q);
                    }).toList();

              if (followed.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Text(
                    local.t("no_patients_available")!,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              }
              if (filtered.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  child: Text(
                    local.t('doctor_no_search_results') ?? 'Aucun resultat.',
                    style: AppStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                );
              }
              return ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: filtered.length,
                itemBuilder: (context, index) {
                  final doc = filtered[index];
                  final data = doc.data();
                  return _patientCard(
                    context: context,
                    data: data,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ViewPatientDetails(patient: doc),
                        ),
                      );
                    },
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        local.t('doctor_patients_count') ?? 'Suivi',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.success,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
          ),
    ),
      ),
    );
  }
}
