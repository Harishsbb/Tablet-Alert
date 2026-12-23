import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/medicine.dart';
import '../services/database_service.dart';
import '../services/image_service.dart';
import '../services/notification_service.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';
import '../widgets/rx_image.dart';
import 'prescription_view_screen.dart';

/// Elderly-friendly form screen to add or edit a parent's medicine schedule,
/// supporting multi-slot time selection (Morning, Afternoon, Night) and
/// automatically linking the parent's shared prescription from the Home page.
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
      backgroundColor: AppConstants.softLavender,
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Medicine' : 'Add Medicine'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppConstants.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: AppConstants.lavenderBorder,
                    width: 1.5,
                  ),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildParentSegmentedPill(),
                      const SizedBox(height: 20),

                      const _FieldLabel('Medicine Name *'),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'e.g., BP Tablet, DILNIP 20MG',
                          prefixIcon: Icon(Icons.medication_rounded, size: 25),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter the medicine name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),

                      // Dosage & Repeat side-by-side on wide screens, stacked on narrow phones
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 520;
                          final dosageField = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _FieldLabel('Dosage *'),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _dosageController,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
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
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                initialValue: _repeatFrequency,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: AppConstants.textDark,
                                ),
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(Icons.repeat_rounded),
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
                                const SizedBox(width: 14),
                                Expanded(child: repeatField),
                              ],
                            );
                          }
                          return Column(
                            children: [
                              dosageField,
                              const SizedBox(height: 16),
                              repeatField,
                            ],
                          );
                        },
                      ),

                      if (_repeatFrequency != AppConstants.freqDaily) ...[
                        const SizedBox(height: 16),
                        _buildWeekdaySelector(),
                      ],
                      const SizedBox(height: 20),

                      // Multiple Time Slot Selection (Morning, Afternoon, Night)
                      _buildTimeSlotsSelector(),
                      const SizedBox(height: 20),

                      // Quick Supply / Purchase Duration Chips
                      _buildSupplyDurationChips(),
                      const SizedBox(height: 14),

                      // Start Date & End Date
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 520;
                          final startCard = _PickerCard(
                            label: 'Start Date *',
                            icon: Icons.calendar_month_rounded,
                            value: AppDateUtils.formatShortDate(_startDate),
                            onTap: _pickStartDate,
                          );
                          final endCard = _PickerCard(
                            label: 'End Date *',
                            icon: Icons.event_busy_rounded,
                            value: AppDateUtils.formatShortDate(_endDate),
                            onTap: _pickEndDate,
                          );

                          if (wide) {
                            return Row(
                              children: [
                                Expanded(child: startCard),
                                const SizedBox(width: 12),
                                Expanded(child: endCard),
                              ],
                            );
                          }
                          return Column(
                            children: [
                              startCard,
                              const SizedBox(height: 12),
                              endCard,
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      _buildEndDateAlertPreview(),
                      const SizedBox(height: 20),

                      // Shared Parent Prescription Card (no repeated upload per tablet!)
                      _buildSharedPrescriptionInfo(),
                      const SizedBox(height: 20),

                      const _FieldLabel('Notes (Optional)'),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _notesController,
                        maxLines: 2,
                        style: const TextStyle(fontSize: 16),
                        decoration: const InputDecoration(
                          hintText: 'e.g., After Breakfast with warm water',
                        ),
                      ),
                      const SizedBox(height: 24),

                      SizedBox(
                        width: double.infinity,
                        height: 58,
                        child: ElevatedButton.icon(
                          onPressed: _isSaving ? null : _saveMedicine,
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : const Icon(Icons.check_rounded, size: 26),
                          label: Text(
                            _isSaving
                                ? 'Saving...'
                                : (_isEditing
                                      ? 'Update Medicine'
                                      : 'Save Medicine'),
                            style: const TextStyle(
                              fontSize: 18.5,
                              fontWeight: FontWeight.w800,
                            ),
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

  Widget _buildParentSegmentedPill() {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppConstants.softLavender,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: AppConstants.lavenderBorder),
      ),
      child: Row(
        children: AppConstants.parents.map((parent) {
          final selected = _selectedParent == parent;
          final avatarAsset = parent == AppConstants.parentMom
              ? AppConstants.momAvatarAsset
              : AppConstants.dadAvatarAsset;

          return Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedParent = parent),
              borderRadius: BorderRadius.circular(28),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: selected
                      ? AppConstants.primaryPurple
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: AppConstants.lightPurple,
                      backgroundImage: AssetImage(avatarAsset),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      parent,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? AppConstants.white
                            : AppConstants.textDark,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildTimeSlotsSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel('Medication Times (Select one or more) *'),
        const SizedBox(height: 10),
        Column(
          children: AppConstants.timeSlots.map((slot) {
            final selected = _selectedSlots.contains(slot);
            final mins =
                _slotMinutes[slot] ??
                AppConstants.defaultSlotMinutes[slot] ??
                480;
            final timeStr = AppDateUtils.formatMinutes(mins);

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: selected
                    ? AppConstants.lightPurple
                    : AppConstants.softLavender,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected
                      ? AppConstants.primaryPurple
                      : AppConstants.lavenderBorder,
                  width: selected ? 1.8 : 1.3,
                ),
              ),
              child: InkWell(
                onTap: () => _toggleSlot(slot),
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        selected
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded,
                        color: selected
                            ? AppConstants.primaryPurple
                            : AppConstants.textMuted,
                        size: 26,
                      ),
                      const SizedBox(width: 12),
                      Icon(
                        _slotIcon(slot),
                        color: AppConstants.primaryPurple,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          slot == AppConstants.slotAfternoon
                              ? 'Afternoon / Evening'
                              : slot,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppConstants.textDark,
                          ),
                        ),
                      ),
                      if (selected)
                        InkWell(
                          onTap: () => _pickSlotTime(slot),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppConstants.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppConstants.primaryPurple.withValues(
                                  alpha: 0.4,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  timeStr,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppConstants.primaryPurple,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.edit_outlined,
                                  size: 15,
                                  color: AppConstants.primaryPurple,
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Text(
                          timeStr,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: AppConstants.textMuted,
                          ),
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppConstants.softLavender,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppConstants.lavenderBorder),
      ),
      child: Row(
        children: [
          if (hasRx)
            Stack(
              children: [
                if (ImageService.isPdfPath(parentRxPaths.first))
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppConstants.urgentRedBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.picture_as_pdf_rounded,
                      color: AppConstants.urgentRed,
                      size: 30,
                    ),
                  )
                else
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: RxImage(
                      path: parentRxPaths.first,
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                    ),
                  ),
                if (parentRxPaths.length > 1)
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppConstants.primaryPurple,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${parentRxPaths.length}P',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            )
          else
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppConstants.lightPurple,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.description_outlined,
                color: AppConstants.primaryPurple,
                size: 28,
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasRx
                      ? "Using $_selectedParent's Saved Prescription (${parentRxPaths.length} ${parentRxPaths.length == 1 ? 'page' : 'pages'})"
                      : "$_selectedParent's Prescription",
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppConstants.textDark,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasRx
                      ? 'Automatically linked to all of $_selectedParent\'s tablets. Add or update pages from the Home page.'
                      : 'Upload 1 or more pages once on the Home page — no need to upload separately for each tablet.',
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppConstants.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (hasRx) ...[
            const SizedBox(width: 8),
            TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppConstants.softLavender,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppConstants.lavenderBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _repeatFrequency == AppConstants.freqWeekly
                ? 'Choose Day of the Week'
                : 'Choose Custom Days',
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppConstants.textDark,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: weekdays.map((day) {
              final selected = _selectedDays.contains(day);
              return FilterChip(
                label: Text(
                  AppDateUtils.weekdayShort(day),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppConstants.white : AppConstants.textDark,
                  ),
                ),
                selected: selected,
                selectedColor: AppConstants.primaryPurple,
                backgroundColor: AppConstants.white,
                checkmarkColor: AppConstants.white,
                onSelected: (value) {
                  setState(() {
                    if (_repeatFrequency == AppConstants.freqWeekly) {
                      _selectedDays = [day];
                    } else {
                      if (value) {
                        if (!_selectedDays.contains(day)) {
                          _selectedDays.add(day);
                        }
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
    final presets = <({String label, int days})>[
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
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: presets.map((preset) {
            final selected = currentDays == preset.days;
            return ChoiceChip(
              label: Text(
                preset.label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: selected ? AppConstants.white : AppConstants.textDark,
                ),
              ),
              selected: selected,
              selectedColor: AppConstants.primaryPurple,
              backgroundColor: AppConstants.softLavender,
              showCheckmark: false,
              onSelected: (_) {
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppConstants.lightPurple.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppConstants.lavenderBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.notifications_active_rounded,
            color: AppConstants.primaryPurple,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$totalDays-day course • Automatic 6-Day Countdown Alerts from '
              '${AppDateUtils.formatShortDate(effectiveFirst)} to '
              '${AppDateUtils.formatShortDate(_endDate)} ("Medicine ends today!").',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppConstants.deepPurple,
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
      _showError('Please select at least one time slot (Morning, Afternoon, or Night).');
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
        content: Text(message, style: const TextStyle(fontSize: 16)),
        backgroundColor: AppConstants.urgentRed,
      ),
    );
  }

  static IconData _slotIcon(String slot) {
    switch (slot) {
      case AppConstants.slotMorning:
        return Icons.wb_sunny_outlined;
      case AppConstants.slotAfternoon:
        return Icons.light_mode_outlined;
      case AppConstants.slotNight:
        return Icons.nights_stay_outlined;
      default:
        return Icons.access_time_rounded;
    }
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppConstants.textDark,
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
        const SizedBox(height: 8),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            decoration: BoxDecoration(
              color: AppConstants.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppConstants.lavenderBorder, width: 1.5),
            ),
            child: Row(
              children: [
                Icon(icon, color: AppConstants.primaryPurple, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppConstants.textDark,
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
