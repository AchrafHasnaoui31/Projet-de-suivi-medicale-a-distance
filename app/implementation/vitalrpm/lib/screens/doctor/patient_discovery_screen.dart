import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/models/user_model.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/screens/doctor/view_patient_details.dart';
import 'package:smarthealth/utils/app_navigation.dart';
import 'package:smarthealth/widgets/bottom_navbar_widget.dart';

class PatientDiscoveryScreen extends StatefulWidget {
  const PatientDiscoveryScreen({super.key});

  @override
  State<PatientDiscoveryScreen> createState() => _PatientDiscoveryScreenState();
}

class _PatientDiscoveryScreenState extends State<PatientDiscoveryScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = false;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _results = [];
  bool _onlyUnassigned = true;
  bool _sortAsc = true;
  late UserModel _doctor;
  late AppLocalizations local;

  @override
  void initState() {
    super.initState();
    _doctor = context.read<UserProvider>().loginUser;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _searchController.text.trim().toLowerCase();
    setState(() => _isLoading = true);
    try {
      final db = FirebaseFirestore.instance;
      final followedSnap = await db
          .collection('usermaster')
          .where('usertype', isEqualTo: 'Patient')
          .where('doctor', isEqualTo: _doctor.doctorId)
          .get();
      final followedIds = followedSnap.docs.map((e) => e.id).toSet();

      final allSnap = await db
          .collection('usermaster')
          .where('usertype', isEqualTo: 'Patient')
          .limit(700)
          .get();

      final filtered = allSnap.docs.where((doc) {
        if (followedIds.contains(doc.id)) return false;
        final d = doc.data();
        final assignedDoctor = (d['doctor'] ?? '').toString().trim();
        final isFree = assignedDoctor.isEmpty ||
            assignedDoctor == 'N/A' ||
            assignedDoctor == 'null';
        if (_onlyUnassigned && !isFree) return false;
        if (q.isEmpty) return true;
        final name =
            '${d['firstName'] ?? ''} ${d['lastName'] ?? ''}'.trim().toLowerCase();
        final email = (d['emailAddress'] ?? d['email'] ?? '')
            .toString()
            .toLowerCase();
        return name.contains(q) || email.contains(q);
      }).toList()
        ..sort((a, b) {
          final an =
              '${a.data()['firstName'] ?? ''} ${a.data()['lastName'] ?? ''}'
                  .trim()
                  .toLowerCase();
          final bn =
              '${b.data()['firstName'] ?? ''} ${b.data()['lastName'] ?? ''}'
                  .trim()
                  .toLowerCase();
          return _sortAsc ? an.compareTo(bn) : bn.compareTo(an);
        });

      if (!mounted) return;
      setState(() => _results = filtered);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _addPatient(QueryDocumentSnapshot<Map<String, dynamic>> patient) async {
    await FirebaseFirestore.instance
        .collection('usermaster')
        .doc(patient.id)
        .update({'doctor': _doctor.doctorId});
    if (!mounted) return;
    setState(() => _results.removeWhere((e) => e.id == patient.id));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(local.t('add') ?? 'Added'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    local = AppLocalizations.of(context)!;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        bottomNavigationBar: const CustomBottomNavigationBar(currentPage: 2),
        appBar: AppBar(
          backgroundColor: AppColors.primary,
          title: Text(
            'Recherche patients',
            style: AppStyles.heading3.copyWith(color: AppColors.textWhite),
          ),
          leading: IconButton(
            onPressed: () => AppNavigation.popOrHome(context),
            icon: Icon(Icons.arrow_back, color: AppColors.textWhite),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _searchController,
              onSubmitted: (_) => _search(),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText:
                    local.t('doctor_search_patients_hint') ?? 'Nom ou email',
                filled: true,
                fillColor: AppColors.surface,
                prefixIcon:
                    Icon(Icons.search_rounded, color: AppColors.textSecondary),
                suffixIcon: _searchController.text.trim().isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear_rounded,
                            color: AppColors.textTertiary),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _results = []);
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  label: const Text('Non assignes seulement'),
                  selected: _onlyUnassigned,
                  onSelected: (v) {
                    setState(() => _onlyUnassigned = v);
                    _search();
                  },
                ),
                FilterChip(
                  label: Text(_sortAsc ? 'Tri A-Z' : 'Tri Z-A'),
                  selected: true,
                  onSelected: (_) {
                    setState(() => _sortAsc = !_sortAsc);
                    _search();
                  },
                ),
                FilledButton.icon(
                  onPressed: _isLoading ? null : _search,
                  icon: const Icon(Icons.manage_search_rounded, size: 18),
                  label: Text(local.t('search') ?? 'Search'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_isLoading) const Center(child: CircularProgressIndicator()),
            if (!_isLoading && _results.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 22),
                child: Text(
                  _searchController.text.trim().isEmpty
                      ? 'Lancez une recherche pour trouver des nouveaux patients.'
                      : (local.t('doctor_no_search_results') ?? 'Aucun resultat.'),
                  style:
                      AppStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
              ),
            ..._results.map((doc) {
              final d = doc.data();
              final name = '${d['firstName'] ?? ''} ${d['lastName'] ?? ''}'.trim();
              final email = (d['emailAddress'] ?? d['email'] ?? '').toString();
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: AppStyles.cardDecoration(
                  borderRadius: AppStyles.radiusMedium,
                  boxShadow: AppStyles.cardShadow,
                ),
                child: ListTile(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ViewPatientDetails(patient: doc),
                      ),
                    );
                  },
                  leading: CircleAvatar(
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    child: Icon(Icons.person_outline_rounded,
                        color: AppColors.primary),
                  ),
                  title: Text(
                    name.isEmpty ? (local.t('patient') ?? 'Patient') : name,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  trailing: FilledButton(
                    onPressed: () => _addPatient(doc),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      backgroundColor: AppColors.primary,
                    ),
                    child: Text(local.t('add') ?? 'Add'),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
