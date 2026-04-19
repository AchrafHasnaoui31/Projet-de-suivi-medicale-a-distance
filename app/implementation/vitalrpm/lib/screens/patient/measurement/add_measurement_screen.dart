import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:smarthealth/app_localizations.dart';
import 'package:smarthealth/const/color_const.dart';
import 'package:smarthealth/const/app_styles.dart';
import 'package:animated_custom_dropdown/custom_dropdown.dart';
import 'package:smarthealth/const/measurement_types.dart';
import 'package:smarthealth/providers/user_provider.dart';
import 'package:smarthealth/widgets/label_date_field_widget.dart';
import 'package:smarthealth/widgets/label_text_field_widget.dart';
import 'package:smarthealth/widgets/label_time_field_widget.dart';
import 'package:smarthealth/widgets/loading_overlay.dart';
import 'package:smarthealth/utils/app_navigation.dart';
import 'package:smarthealth/utils/measurement_patient_id.dart';
import 'package:smarthealth/services/miband_service.dart';
import 'package:smarthealth/services/zepp_health_service.dart';
import 'package:permission_handler/permission_handler.dart';

class AddMeasurementScreen extends StatefulWidget {
  const AddMeasurementScreen({super.key, this.type, this.patientId});

  final String? type;
  final String? patientId;

  @override
  State<AddMeasurementScreen> createState() => _AddMeasurementScreenState();
}

class _AddMeasurementScreenState extends State<AddMeasurementScreen> {
  late UserProvider userProvider;
  late bool isUserDoctor;
  bool _isReadingFromBand = false;
  bool _isLiveReadingFromBand = false;
  bool _isImportingFromZepp = false;
  StreamSubscription<int>? _heartRateSub;
  dynamic _connectedBandDevice;
  Future<void> Function()? _endMiBandRealtimeSession;
  
  @override
  void initState() {
    userProvider = context.read<UserProvider>();
    isUserDoctor = userProvider.loginUser.userType.toLowerCase() == "doctor";
    if (widget.type != null) {
      selectedMeasurementType = widget.type;
    }
    super.initState();
  }

  @override
  void dispose() {
    _heartRateSub?.cancel();
    final end = _endMiBandRealtimeSession;
    _endMiBandRealtimeSession = null;
    final d = _connectedBandDevice;
    _connectedBandDevice = null;
    if (end != null) {
      end().whenComplete(() => d?.disconnect());
    } else if (d != null) {
      d.disconnect();
    }
    super.dispose();
  }

  String? selectedMeasurementType;

  final sysController = TextEditingController();
  final diaController = TextEditingController();
  final readingController = TextEditingController();
  final notesController = TextEditingController();
  final dateController = TextEditingController();
  final timeController = TextEditingController();

  String selectedTime = "${TimeOfDay.now().hour < 10 ? "0" : ""}${TimeOfDay.now().hour}:${TimeOfDay.now().minute < 10 ? "0" : ""}${TimeOfDay.now().minute}";
  String selectedDate = DateTime.now().toString();

  String? selectedMealType;

  void resetVariables() {
    // Don't reset the selected measurement type, only the input fields
    selectedMealType = null;
    sysController.clear();
    diaController.clear();
    readingController.clear();
    notesController.clear();
    dateController.clear();
    timeController.clear();
  }

  final _formKey = GlobalKey<FormState>();

  void _submitForm() {
    if (_formKey.currentState!.validate()) {
      addMeasurement();
    }
  }

  late AppLocalizations local;

  @override
  Widget build(BuildContext context) {
    final local = AppLocalizations.of(context)!;
    var screenWidth = MediaQuery.of(context).size.width;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        AppNavigation.popOrHome(context);
      },
      child: Scaffold(
      backgroundColor: AppColors.scaffoldBackground,
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              children: [
                // Modern Header
                Container(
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
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: AppColors.textWhite.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: GestureDetector(
                                onTap: () => AppNavigation.popOrHome(context),
                                child: Icon(
                                  Icons.arrow_back,
                                  color: AppColors.textWhite,
                                  size: 24,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Text(
                          local.t('add_measurement')!,
                          style: AppStyles.heading2.copyWith(
                            color: AppColors.textWhite,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          local.t('keep_track_of_measurements')!,
                          style: AppStyles.bodyMedium.copyWith(
                            color: AppColors.textWhite.withOpacity(0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                
                // Form Content
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Measurement Type Section
                        _buildSectionHeader(
                          title: local.t('measurement_type')!,
                          icon: Icons.category,
                        ),
                        const SizedBox(height: 16),
                        
                        Container(
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: DropdownButtonFormField<String>(
                            value: selectedMeasurementType,
                            hint: Text(
                              local.t('select_measurement_type')!,
                              style: AppStyles.bodyMedium.copyWith(
                                color: AppColors.textTertiary,
                              ),
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                            style: AppStyles.bodyMedium.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                            dropdownColor: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            isExpanded: true,
                            items: (() {
                              const hiddenInMenu = {
                                'Steps',
                                'Battery Level',
                                'Active Calories',
                              };
                              final visibleTypes = MeasurementTypes.measurementTypes
                                  .where((t) => !hiddenInMenu.contains(t))
                                  .toList();
                              if (selectedMeasurementType != null &&
                                  !visibleTypes.contains(selectedMeasurementType)) {
                                visibleTypes.add(selectedMeasurementType!);
                              }
                              return visibleTypes.map((String value) {
                                return DropdownMenuItem<String>(
                                  value: value,
                                  child: Text(
                                    value,
                                    style: AppStyles.bodyMedium.copyWith(
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                );
                              }).toList();
                            })(),
                            onChanged: (String? newValue) {
                              print('Dropdown onChanged called with: $newValue');
                              if (newValue != 'Heart Rate' &&
                                  _isLiveReadingFromBand) {
                                _stopLiveHeartRate();
                              }
                              setState(() {
                                selectedMeasurementType = newValue;
                                print('Updated selectedMeasurementType to: $selectedMeasurementType');
                                // Don't reset variables immediately, let the form show first
                              });
                            },
                          ),
                        ),
                        
                        if (selectedMeasurementType != null && selectedMeasurementType!.isNotEmpty) ...[
                          const SizedBox(height: 32),
                          
                          // Dynamic Form Fields
                          _buildMeasurementForm(),
                          
                          const SizedBox(height: 32),
                          
                          // Date & Time Section
                          _buildSectionHeader(
                            title: "Date & Time",
                            icon: Icons.schedule,
                          ),
                          const SizedBox(height: 16),
                          
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: TextFormField(
                            controller: dateController,
                            readOnly: true,
                            decoration: InputDecoration(
                              hintText: 'Select date',
                              prefixIcon: Icon(
                                Icons.calendar_today,
                                color: AppColors.textTertiary,
                              ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.all(16),
                              hintStyle: AppStyles.bodyMedium.copyWith(
                                color: AppColors.textTertiary,
                              ),
                            ),
                            style: AppStyles.bodyMedium.copyWith(
                              color: AppColors.textPrimary,
                            ),
                            onTap: () async {
                              DateTime? pickedDate = await showDatePicker(
                                context: context,
                                initialDate: DateTime.now(),
                                firstDate: DateTime(2000),
                                lastDate: DateTime.now(),
                              );
                              if (pickedDate != null) {
                                setState(() {
                                  selectedDate = pickedDate.toString().split(' ')[0];
                                  dateController.text = selectedDate;
                                });
                              }
                            },
                          ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: TextFormField(
                            controller: timeController,
                            readOnly: true,
                            decoration: InputDecoration(
                              hintText: 'Select time',
                              prefixIcon: Icon(
                                Icons.access_time,
                                color: AppColors.textTertiary,
                              ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.all(16),
                              hintStyle: AppStyles.bodyMedium.copyWith(
                                color: AppColors.textTertiary,
                              ),
                            ),
                            style: AppStyles.bodyMedium.copyWith(
                              color: AppColors.textPrimary,
                            ),
                            onTap: () async {
                              TimeOfDay? pickedTime = await showTimePicker(
                                context: context,
                                initialTime: TimeOfDay.now(),
                              );
                              if (pickedTime != null) {
                                setState(() {
                                  selectedTime = "${pickedTime.hour.toString().padLeft(2, '0')}:${pickedTime.minute.toString().padLeft(2, '0')}";
                                  timeController.text = selectedTime;
                                });
                              }
                            },
                          ),
                                ),
                              ),
                            ],
                          ),
                          
                          const SizedBox(height: 32),
                          
                          // Notes Section
                          _buildSectionHeader(
                            title: "Additional Notes",
                            icon: Icons.note_add,
                          ),
                          const SizedBox(height: 16),
                          
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: TextFormField(
                              controller: notesController,
                              maxLines: 4,
                              decoration: InputDecoration(
                                hintText: 'Add any additional notes...',
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.all(16),
                                hintStyle: AppStyles.bodyMedium.copyWith(
                                  color: AppColors.textTertiary,
                                ),
                              ),
                              style: AppStyles.bodyMedium.copyWith(
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          
                          const SizedBox(height: 32),
                          
                          // Submit Button
                          Container(
                            width: double.infinity,
                            height: 56,
                            decoration: AppStyles.gradientDecoration(),
                            child: ElevatedButton(
                              onPressed: _submitForm,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: Text(
                                'Save Measurement',
                                style: AppStyles.bodyLarge.copyWith(
                                  color: AppColors.textWhite,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildSectionHeader({required String title, required IconData icon}) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            color: AppColors.primary,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: AppStyles.heading4.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildMeasurementForm() {
    String type = selectedMeasurementType ?? "";
    
    switch (type) {
      case "Blood Pressure":
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: LabelTextFieldWidget(
                      controller: sysController,
                      label: "Systolic",
                      hintText: "Value (mmHg)",
                      textInputType: TextInputType.number,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: LabelTextFieldWidget(
                      controller: diaController,
                      label: "Diastolic",
                      hintText: "Value (mmHg)",
                      textInputType: TextInputType.number,
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      case "Heart Rate":
        return Column(
          children: [
            Container(
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: LabelTextFieldWidget(
                controller: readingController,
                label: "Heart Rate",
                hintText: "Value (bpm)",
                textInputType: TextInputType.number,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isReadingFromBand ? null : _readHeartRateFromMiBand,
                icon: _isReadingFromBand
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.bluetooth_searching),
                label: Text(
                  _isReadingFromBand
                      ? 'Reading from Mi Band 4...'
                      : 'Read from Mi Band 4',
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed:
                    _isImportingFromZepp ? null : _importHeartRateFromZeppLife,
                icon: _isImportingFromZepp
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync),
                label: Text(
                  _isImportingFromZepp
                      ? 'Importing from Zepp Life...'
                      : 'Import from Zepp Life (official)',
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isLiveReadingFromBand
                    ? _stopLiveHeartRate
                    : _startLiveHeartRate,
                icon: Icon(
                  _isLiveReadingFromBand ? Icons.stop_circle : Icons.graphic_eq,
                ),
                label: Text(
                  _isLiveReadingFromBand
                      ? 'Stop live heart rate'
                      : 'Start live heart rate',
                ),
              ),
            ),
          ],
        );
      default:
        final unit = _getUnitForType(type);
        final unitSuffix = unit.isNotEmpty ? ' ($unit)' : '';
        return Container(
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: LabelTextFieldWidget(
            controller: readingController,
            label: "Measurement Reading$unitSuffix",
            hintText: "Enter value$unitSuffix",
            textInputType: TextInputType.number,
          ),
        );
    }
  }

  Future<void> addMeasurement() async {
    final LoadingOverlay overlay = LoadingOverlay.of(context);
    overlay.show();
    
    try {
      final db = FirebaseFirestore.instance;
      final measurementsRef = db.collection('measurements');
      
      final String type = selectedMeasurementType!;
      final String readingText = readingController.text.trim();
      final String systolicText = sysController.text.trim();
      final String diastolicText = diaController.text.trim();

      // NOTE:
      // Other screens (measurement_history_screen / assessment_history_screen)
      // expect `reading` to be:
      // - a String for all non-BP measurements (used with `double.parse(...)`)
      // - a Map with `systolic`/`diastolic` for Blood Pressure
      dynamic readingData;
      
      if (type == "Blood Pressure") {
        readingData = {
          'systolic': systolicText,
          'diastolic': diastolicText,
        };
      } else {
        readingData = readingText;
      }

      final docRef = measurementsRef.doc();
      await docRef.set({
        'docId': docRef.id,
        'patientId': isUserDoctor
            ? widget.patientId
            : measurementPatientId(userProvider.loginUser),
        'type': type,
        'reading': readingData,
        'unit': _getUnitForType(type),
        'date': selectedDate.split(' ')[0],
        'time': selectedTime,
        'notes': notesController.text.trim(),
        'timestamp': Timestamp.now(),
      });
      
      overlay.hide();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Measurement added successfully!'),
            backgroundColor: AppColors.success,
          ),
        );
        AppNavigation.popOrHome(context);
      }
    } catch (e) {
      overlay.hide();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding measurement: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _readHeartRateFromMiBand() async {
    setState(() => _isReadingFromBand = true);
    try {
      final device = await MiBandService.scanAndPickMiBand();
      final bpm = await MiBandService.readHeartRateFromDevice(device);
      if (!mounted) return;
      setState(() {
        selectedMeasurementType = 'Heart Rate';
        readingController.text = bpm.toString();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Heart rate captured: $bpm bpm'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to read from Mi Band: $e'),
          backgroundColor: AppColors.error,
          action: msg.toLowerCase().contains('permission')
              ? SnackBarAction(
                  label: 'Settings',
                  onPressed: () {
                    openAppSettings();
                  },
                )
              : null,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isReadingFromBand = false);
      }
    }
  }

  Future<void> _startLiveHeartRate() async {
    if (_isLiveReadingFromBand) return;
    setState(() => _isLiveReadingFromBand = true);
    try {
      final streamConn = await MiBandService.connectAndStreamHeartRate();
      _connectedBandDevice = streamConn.device;
      _endMiBandRealtimeSession = streamConn.endRealtimeSession;
      _heartRateSub?.cancel();
      _heartRateSub = streamConn.heartRateStream.listen((bpm) {
        if (!mounted) return;
        setState(() {
          selectedMeasurementType = 'Heart Rate';
          readingController.text = bpm.toString();
        });
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Live heart rate started'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLiveReadingFromBand = false);
        final msg = e.toString();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to start live heart rate: $e'),
            backgroundColor: AppColors.error,
            action: msg.toLowerCase().contains('permission')
                ? SnackBarAction(
                    label: 'Settings',
                    onPressed: () {
                      openAppSettings();
                    },
                  )
                : null,
          ),
        );
      }
    }
  }

  Future<void> _importHeartRateFromZeppLife() async {
    if (_isImportingFromZepp) return;
    setState(() => _isImportingFromZepp = true);
    try {
      final bpm = await ZeppHealthService.getLatestHeartRateBpm();
      if (!mounted) return;
      setState(() {
        selectedMeasurementType = 'Heart Rate';
        readingController.text = bpm.toString();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Imported from Zepp Life/Health Connect: $bpm bpm'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Zepp Life import failed: $e'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isImportingFromZepp = false);
      }
    }
  }

  Future<void> _stopLiveHeartRate() async {
    await _heartRateSub?.cancel();
    _heartRateSub = null;
    final end = _endMiBandRealtimeSession;
    _endMiBandRealtimeSession = null;
    if (end != null) await end();
    final d = _connectedBandDevice;
    _connectedBandDevice = null;
    if (d != null) {
      await d.disconnect();
    }
    if (mounted) {
      setState(() => _isLiveReadingFromBand = false);
    }
  }

  String _getUnitForType(String type) {
    switch (type) {
      case "Body Temperature":
        return "°C";
      case "Heart Rate":
        return "bpm";
      case "Respiratory Rate":
        return "bpm";
      case "Blood Oxygen Saturation":
        return "%";
      case "Blood Pressure":
        return "mmHg";
      case "Steps":
        return "steps";
      case "Hydration":
        return "ml";
      case "Active Calories":
        return "kcal";
      case "Battery Level":
        return "%";
      default:
        return "";
    }
  }
}

