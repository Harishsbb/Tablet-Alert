import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../design_system/components/app_surface_card.dart';
import '../design_system/components/medication_time_indicator.dart';
import '../design_system/components/parent_profile_switcher.dart';
import '../design_system/motion/app_motion.dart';
import '../models/medicine.dart';
import '../services/database_service.dart';
import '../services/image_service.dart';
import '../services/notification_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';
import '../widgets/rx_image.dart';
import 'prescription_view_screen.dart';

/// Accessible form screen to add or edit a parent's medicine schedule,
/// supporting multi-slot selection (Morning, Afternoon/Evening, Night),
/// customizable clock times, supply duration presets, and automatic refill alerts.
class AddMedicineScreen extends StatefulWidget {
  const AddMedicineScreen({
    super.key,
    required this.initialParent,
    this.existingMedicine,
  });

  final String initialParent;
  final Medicine? existingMedicine;

  @override
  State<AddMedicineScreen> createState() => _AddMedicineScreenState();
}

class _AddMedicineScreenState extends State<AddMedicineScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController();
  final _notesController = TextEditingController();

  late String _selectedParent;
  late Set<String> _selectedSlots;
  late Map<String, int> _slotMinutes;
  late String _repeatFrequency;
  late List<int> _selectedDays;
  late DateTime _startDate;
  late DateTime _endDate;
  bool _isSaving = false;

  bool get _isEditing => widget.existingMedicine != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingMedicine;
    _slotMinutes = Map<String, int>.from(AppConstants.defaultSlotMinutes);

    if (existing != null) {
      _selectedParent = existing.parentName;
      _nameController.text = existing.medicineName;
      _dosageController.text = existing.dosage;
      _notesController.text = existing.notes ?? '';
      _selectedSlots = existing.effectiveTimeSlots.toSet();
      for (final slot in _selectedSlots) {
        _slotMinutes[slot] = existing.minutesForSlot(slot);
      }
      _repeatFrequency = existing.repeatFrequency;
      _selectedDays = List<int>.from(existing.customDays);
      _startDate = AppDateUtils.dateOnly(existing.startDate);
      _endDate = AppDateUtils.dateOnly(existing.endDate);
    } else {
      final today = AppDateUtils.dateOnly(DateTime.now());
      _selectedParent = widget.initialParent;
      _selectedSlots = {AppConstants.slotMorning};
      _repeatFrequency = AppConstants.freqDaily;
      _selectedDays = [today.weekday];
      _startDate = today;
      _endDate = today.add(const Duration(days: 29));
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(FLucideIcons.arrowLeft, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(_isEditing ? 'Edit Medicine' : 'Add Medicine'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxFormWidth,
              ),
              child: AppSurfaceCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _FieldLabel('Parent Profile *'),
                      const SizedBox(height: AppSpacing.xs),
                      ParentProfileSwitcher(
                        selectedParent: _selectedParent,
                        onChanged: (parent) =>
                            setState(() => _selectedParent = parent),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      const _FieldLabel('Medicine Name *'),
                      const SizedBox(height: AppSpacing.xs),
                      TextFormField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        style: AppTypography.bodyMedium,
                        decoration: const InputDecoration(
                          hintText: 'e.g., BP Tablet, DILNIP 20MG',
                          prefixIcon: Icon(
                            FLucideIcons.pill,
                            size: 19,
                            color: AppColors.forestGreen,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter the medicine name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),

                      LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 520;
                          final dosageField = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _FieldLabel('Dosage *'),
                              const SizedBox(height: AppSpacing.xs),
                              TextFormField(
                                controller: _dosageController,
                                style: AppTypography.bodyMedium,
                                decoration: const InputDecoration(
                                  hintText: 'e.g., 1 Tablet',
                                ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Enter dosage';
                                  }
                                  return null;
                                },
                              ),
                            ],
                          );
                          final repeatField = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _FieldLabel('Repeat *'),
                              const SizedBox(height: AppSpacing.xs),
                              DropdownButtonFormField<String>(
                                initialValue: _repeatFrequency,
                                style: AppTypography.bodyMedium,
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(
                                    FLucideIcons.repeat,
                                    size: 18,
                                    color: AppColors.forestGreen,
                                  ),
                                ),
                                items: AppConstants.repeatFrequencies
                                    .map(
                                      (f) => DropdownMenuItem(
                                        value: f,
                                        child: Text(f),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (value) {
                                  if (value == null) return;
                                  setState(() {
                                    _repeatFrequency = value;
                                    if (value == AppConstants.freqWeekly &&
                                        _selectedDays.isEmpty) {
                                      _selectedDays = [_startDate.weekday];
                                    } else if (value ==
                                            AppConstants.freqWeekly &&
                                        _selectedDays.length > 1) {
                                      _selectedDays = [_selectedDays.first];
                                    } else if (value ==
                                            AppConstants.freqCustom &&
                                        _selectedDays.isEmpty) {
                                      _selectedDays = [_startDate.weekday];
                                    }
                                  });
                                },
                              ),
                            ],
                          );

                          if (wide) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: dosageField),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(child: repeatField),
                              ],
                            );
                          }
                          return Column(
                            children: [
                              dosageField,
                              const SizedBox(height: AppSpacing.md),
                              repeatField,
                            ],
                          );
                        },
                      ),

                      if (_repeatFrequency != AppConstants.freqDaily) ...[
                        const SizedBox(height: AppSpacing.md),
                        _buildWeekdaySelector(),
                      ],
                      const SizedBox(height: AppSpacing.lg),

                      const FDivider(),
                      const SizedBox(height: AppSpacing.lg),

                      _buildTimeSlotsSelector(),
                      const SizedBox(height: AppSpacing.lg),

                      _buildSupplyDurationChips(),
                      const SizedBox(height: AppSpacing.sm),

                      LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 520;
                          final startCard = _PickerCard(
                            label: 'Start Date *',
                            icon: FLucideIcons.calendar,
                            value: AppDateUtils.formatShortDate(_startDate),
                            onTap: _pickStartDate,
                          );
                          final endCard = _PickerCard(
                            label: 'End Date *',
                            icon: FLucideIcons.calendarClock,
                            value: AppDateUtils.formatShortDate(_endDate),
                            onTap: _pickEndDate,
                          );

                          if (wide) {
                            return Row(
                              children: [
                                Expanded(child: startCard),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(child: endCard),
                              ],
                            );
                          }
                          return Column(
                            children: [
                              startCard,
                              const SizedBox(height: AppSpacing.sm),
                              endCard,
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      _buildEndDateAlertPreview(),
                      const SizedBox(height: AppSpacing.lg),

                      _buildSharedPrescriptionInfo(),
                      const SizedBox(height: AppSpacing.lg),

                      const _FieldLabel('Notes (Optional)'),
                      const SizedBox(height: AppSpacing.xs),
                      TextFormField(
                        controller: _notesController,
                        maxLines: 2,
                        style: AppTypography.body,
                        decoration: const InputDecoration(
                          hintText: 'e.g., After breakfast with warm water',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      SizedBox(
                        width: double.infinity,
                        height: AppSpacing.buttonHeightLg,
                        child: ElevatedButton.icon(
                          onPressed: _isSaving ? null : _saveMedicine,
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: AppColors.textOnLime,
                                    strokeWidth: 2.2,
                                  ),
                                )
                              : const Icon(FLucideIcons.check, size: 20),
                          label: Text(
                            _isSaving
                                ? 'Saving...'
                                : (_isEditing
                                      ? 'Update Medicine'
                                      : 'Save Medicine'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTimeSlotsSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel('Medication Times (Select one or more) *'),
        const SizedBox(height: AppSpacing.xs),
        Column(
          children: AppConstants.timeSlots.map((slot) {
            final selected = _selectedSlots.contains(slot);
            final mins =
                _slotMinutes[slot] ??
                AppConstants.defaultSlotMinutes[slot] ??
                480;
            final timeStr = AppDateUtils.formatMinutes(mins);
            final displayName = slot == AppConstants.slotAfternoon
                ? 'Afternoon / Evening'
                : slot;

            return Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.xs),
              decoration: BoxDecoration(
                color: selected ? AppColors.limeTint : AppColors.background,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(
                  color: selected
                      ? AppColors.forestGreen
                      : AppColors.border,
                  width: selected ? 1.5 : 1.1,
                ),
              ),
              child: InkWell(
                onTap: () => _toggleSlot(slot),
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      FCheckbox(
                        value: selected,
                        onChange: (_) => _toggleSlot(slot),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Icon(
                        MedicationTimeIndicator.iconForSlot(slot),
                        size: 18,
                        color: AppColors.forestGreen,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          displayName,
                          style: AppTypography.subtitle.copyWith(fontSize: 15),
                        ),
                      ),
                      if (selected)
                        InkWell(
                          onTap: () => _pickSlotTime(slot),
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusSm,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusSm,
                              ),
                              border: Border.all(
                                color: AppColors.borderStrong,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  timeStr,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.forestGreen,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                const Icon(
                                  FLucideIcons.pencil,
                                  size: 13,
                                  color: AppColors.forestGreen,
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Text(
                          timeStr,
                          style: AppTypography.bodyMuted,
                        ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildSharedPrescriptionInfo() {
    final db = DatabaseService.instance;
    final parentRxPaths = db.isInitialized
        ? db
              .getParentPrescriptionPaths(_selectedParent)
              .where((p) => ImageService.instance.imageExists(p))
              .toList()
        : const <String>[];
    final hasRx = parentRxPaths.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          if (hasRx)
            Stack(
              children: [
                if (ImageService.isPdfPath(parentRxPaths.first))
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.errorBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      FLucideIcons.fileText,
                      color: AppColors.error,
                      size: 22,
                    ),
                  )
                else
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: RxImage(
                      path: parentRxPaths.first,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  ),
                if (parentRxPaths.length > 1)
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.forestGreen,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        '${parentRxPaths.length}P',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textOnDark,
                        ),
                      ),
                    ),
                  ),
              ],
            )
          else
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: const Icon(
                FLucideIcons.fileText,
                color: AppColors.forestGreen,
                size: 20,
              ),
            ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasRx
                      ? "Using $_selectedParent's Saved Prescription (${parentRxPaths.length} ${parentRxPaths.length == 1 ? 'page' : 'pages'})"
                      : "$_selectedParent's Prescription",
                  style: AppTypography.subtitle.copyWith(fontSize: 14.5),
                ),
                const SizedBox(height: 2),
                Text(
                  hasRx
                      ? 'Automatically linked to all of $_selectedParent\'s tablets.'
                      : 'Upload once from the Home page — shared across all tablets.',
                  style: AppTypography.bodyMuted.copyWith(fontSize: 12.5),
                ),
              ],
            ),
          ),
          if (hasRx) ...[
            const SizedBox(width: AppSpacing.xs),
            FButton(
              variant: .outline,
              size: .sm,
              onPress: () {
                Navigator.of(context).push(
                  ClinicalPageRoute<void>(
                    builder: (_) => PrescriptionViewScreen(
                      imagePaths: parentRxPaths,
                      title: "$_selectedParent's Prescription",
                    ),
                  ),
                );
              },
              child: const Text('View'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWeekdaySelector() {
    const weekdays = [
      DateTime.monday,
      DateTime.tuesday,
      DateTime.wednesday,
      DateTime.thursday,
      DateTime.friday,
      DateTime.saturday,
      DateTime.sunday,
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _repeatFrequency == AppConstants.freqWeekly
                ? 'Choose Day of the Week'
                : 'Choose Custom Days',
            style: AppTypography.label.copyWith(color: AppColors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: weekdays.map((day) {
              final selected = _selectedDays.contains(day);
              return _SelectableChip(
                label: AppDateUtils.weekdayShort(day),
                selected: selected,
                onTap: () {
                  setState(() {
                    if (_repeatFrequency == AppConstants.freqWeekly) {
                      _selectedDays = [day];
                    } else {
                      if (!selected) {
                        _selectedDays.add(day);
                      } else if (_selectedDays.length > 1) {
                        _selectedDays.remove(day);
                      }
                    }
                  });
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSupplyDurationChips() {
    const presets = <({String label, int days})>[
      (label: '1 Week', days: 7),
      (label: '15 Days', days: 15),
      (label: '1 Month', days: 30),
      (label: '2 Months', days: 60),
      (label: '3 Months', days: 90),
    ];

    final currentDays = _endDate.difference(_startDate).inDays + 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel('Tablet Supply / Purchase Duration'),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: presets.map((preset) {
            final selected = currentDays == preset.days;
            return _SelectableChip(
              label: preset.label,
              selected: selected,
              onTap: () {
                setState(() {
                  _endDate = _startDate.add(Duration(days: preset.days - 1));
                });
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildEndDateAlertPreview() {
    final firstAlert = _endDate.subtract(const Duration(days: 5));
    final effectiveFirst = firstAlert.isBefore(_startDate)
        ? _startDate
        : firstAlert;
    final totalDays = _endDate.difference(_startDate).inDays + 1;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.limeTint,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(
          color: AppColors.electricLime.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            FLucideIcons.bellRing,
            color: AppColors.forestGreen,
            size: 18,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              '$totalDays-day course · Automatic 6-day refill countdown alerts from '
              '${AppDateUtils.formatShortDate(effectiveFirst)} to '
              '${AppDateUtils.formatShortDate(_endDate)}.',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.forestGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _toggleSlot(String slot) {
    setState(() {
      if (_selectedSlots.contains(slot)) {
        if (_selectedSlots.length > 1) {
          _selectedSlots.remove(slot);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Keep at least one medication time selected.'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      } else {
        _selectedSlots.add(slot);
      }
    });
  }

  Future<void> _pickSlotTime(String slot) async {
    final currentMins =
        _slotMinutes[slot] ?? AppConstants.defaultSlotMinutes[slot] ?? 480;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: currentMins ~/ 60,
        minute: currentMins % 60,
      ),
    );
    if (picked != null) {
      setState(() {
        _slotMinutes[slot] = picked.hour * 60 + picked.minute;
      });
    }
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        _startDate = AppDateUtils.dateOnly(picked);
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate;
        }
      });
    }
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate.isBefore(_startDate) ? _startDate : _endDate,
      firstDate: _startDate,
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _endDate = AppDateUtils.dateOnly(picked));
    }
  }

  Future<void> _saveMedicine() async {
    if (!_formKey.currentState!.validate()) return;
    if (_endDate.isBefore(_startDate)) {
      _showError('End date cannot be earlier than start date.');
      return;
    }
    if (_repeatFrequency != AppConstants.freqDaily && _selectedDays.isEmpty) {
      _showError('Please choose at least one day of the week.');
      return;
    }
    if (_selectedSlots.isEmpty) {
      _showError(
        'Please select at least one time slot (Morning, Afternoon, or Night).',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final existing = widget.existingMedicine;
      final id = existing?.id ?? const Uuid().v4();
      final notes = _notesController.text.trim();

      final orderedSlots = AppConstants.timeSlots
          .where((s) => _selectedSlots.contains(s))
          .toList();
      final selectedSlotTimes = <String, int>{
        for (final s in orderedSlots)
          s: _slotMinutes[s] ?? AppConstants.defaultSlotMinutes[s] ?? 480,
      };
      final firstSlotMins = selectedSlotTimes[orderedSlots.first]!;

      final db = DatabaseService.instance;
      final sharedRx = db.getParentPrescriptionPath(_selectedParent);

      final medicine = Medicine(
        id: id,
        parentName: _selectedParent,
        medicineName: _nameController.text.trim(),
        dosage: _dosageController.text.trim(),
        hour: firstSlotMins ~/ 60,
        minute: firstSlotMins % 60,
        repeatFrequency: _repeatFrequency,
        customDays: _repeatFrequency == AppConstants.freqDaily
            ? <int>[]
            : (List<int>.from(_selectedDays)..sort()),
        startDate: _startDate,
        endDate: _endDate,
        prescriptionImagePath: sharedRx ?? existing?.prescriptionImagePath,
        notes: notes.isEmpty ? null : notes,
        isActive: existing?.isActive ?? true,
        createdAt: existing?.createdAt,
        timeSlots: orderedSlots,
        slotTimes: selectedSlotTimes,
      );

      await db.saveMedicine(medicine);
      await NotificationService.instance.scheduleMedicineNotifications(
        medicine,
      );

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      _showError('Failed to save medicine: $e');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.error,
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: AppTypography.label.copyWith(
        fontSize: 13.5,
        color: AppColors.textPrimary,
      ),
    );
  }
}

class _SelectableChip extends StatelessWidget {
  const _SelectableChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.forestGreen : AppColors.surface,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          border: Border.all(
            color: selected ? AppColors.forestGreen : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.textOnDark : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _PickerCard extends StatelessWidget {
  const _PickerCard({
    required this.label,
    required this.icon,
    required this.value,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(label),
        const SizedBox(height: AppSpacing.xs),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          child: Container(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Icon(icon, color: AppColors.forestGreen, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    value,
                    style: AppTypography.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
