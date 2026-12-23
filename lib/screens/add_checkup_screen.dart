import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/checkup.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';

/// Elderly-friendly form screen to add or edit a doctor checkup appointment.
class AddCheckupScreen extends StatefulWidget {
  const AddCheckupScreen({
    super.key,
    required this.initialParent,
    this.existingCheckup,
  });

  final String initialParent;
  final Checkup? existingCheckup;

  @override
  State<AddCheckupScreen> createState() => _AddCheckupScreenState();
}

class _AddCheckupScreenState extends State<AddCheckupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _doctorController = TextEditingController();
  final _notesController = TextEditingController();

  late String _selectedParent;
  late DateTime _appointmentDate;
  late TimeOfDay _appointmentTime;
  bool _isSaving = false;

  bool get _isEditing => widget.existingCheckup != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingCheckup;
    if (existing != null) {
      _selectedParent = existing.parentName;
      _titleController.text = existing.checkupTitle;
      _doctorController.text = existing.doctorOrHospital;
      _notesController.text = existing.notes ?? '';
      _appointmentDate = AppDateUtils.dateOnly(existing.appointmentDateTime);
      _appointmentTime = TimeOfDay(
        hour: existing.appointmentDateTime.hour,
        minute: existing.appointmentDateTime.minute,
      );
    } else {
      final defaultDate = AppDateUtils.dateOnly(
        DateTime.now().add(const Duration(days: 7)),
      );
      _selectedParent = widget.initialParent;
      _appointmentDate = defaultDate;
      _appointmentTime = const TimeOfDay(hour: 10, minute: 30);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _doctorController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final threeDaysBefore = _appointmentDate.subtract(const Duration(days: 3));
    final oneDayBefore = _appointmentDate.subtract(const Duration(days: 1));

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Checkup' : 'Add Doctor Checkup'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '1. Select Parent',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppConstants.deepPurple,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: AppConstants.parents.map((parent) {
                        final selected = _selectedParent == parent;
                        final avatarAsset = parent == AppConstants.parentMom
                            ? AppConstants.momAvatarAsset
                            : AppConstants.dadAvatarAsset;
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: parent == AppConstants.parentMom ? 8 : 0,
                              left: parent == AppConstants.parentDad ? 8 : 0,
                            ),
                            child: InkWell(
                              onTap: () =>
                                  setState(() => _selectedParent = parent),
                              borderRadius: BorderRadius.circular(24),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppConstants.primaryPurple
                                      : AppConstants.white,
                                  borderRadius: BorderRadius.circular(24),
                                  border: Border.all(
                                    color: selected
                                        ? AppConstants.primaryPurple
                                        : AppConstants.lavenderBorder,
                                    width: 2,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    CircleAvatar(
                                      radius: 18,
                                      backgroundColor: AppConstants.lightPurple,
                                      backgroundImage: AssetImage(avatarAsset),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      parent,
                                      style: TextStyle(
                                        fontSize: 20,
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
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),

                    const Text(
                      '2. Appointment Details',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppConstants.deepPurple,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _titleController,
                      textCapitalization: TextCapitalization.words,
                      style: const TextStyle(fontSize: 18),
                      decoration: const InputDecoration(
                        labelText: 'Checkup Title *',
                        hintText: 'e.g., Heart Checkup, Blood Sugar Review',
                        prefixIcon: Icon(Icons.medical_services_outlined, size: 26),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter a checkup title';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _doctorController,
                      textCapitalization: TextCapitalization.words,
                      style: const TextStyle(fontSize: 18),
                      decoration: const InputDecoration(
                        labelText: 'Hospital / Doctor Name *',
                        hintText: 'e.g., Dr. Sharma - City Care Hospital',
                        prefixIcon: Icon(Icons.local_hospital_outlined, size: 26),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter doctor or hospital name';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),

                    const Text(
                      '3. Date & Time',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppConstants.deepPurple,
                      ),
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth >= 540;
                        final dateTile = _PickerCard(
                          icon: Icons.calendar_month_rounded,
                          label: 'Appointment Date',
                          value: AppDateUtils.formatShortDate(_appointmentDate),
                          onTap: _pickDate,
                        );
                        final timeTile = _PickerCard(
                          icon: Icons.access_time_filled,
                          label: 'Appointment Time',
                          value: AppDateUtils.formatTime(
                            _appointmentTime.hour,
                            _appointmentTime.minute,
                          ),
                          onTap: _pickTime,
                        );
                        if (isWide) {
                          return Row(
                            children: [
                              Expanded(child: dateTile),
                              const SizedBox(width: 14),
                              Expanded(child: timeTile),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            dateTile,
                            const SizedBox(height: 12),
                            timeTile,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),

                    // Automatic Checkup Reminders Preview
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppConstants.lightPurple.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppConstants.lavenderBorder),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.notifications_active_rounded,
                            color: AppConstants.primaryPurple,
                            size: 26,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Automatic Checkup Reminders',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: AppConstants.deepPurple,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '• 3 days before: ${AppDateUtils.formatShortDate(threeDaysBefore)}\n'
                                  '• 1 day before: ${AppDateUtils.formatShortDate(oneDayBefore)}\n'
                                  '• On appointment day: ${AppDateUtils.formatShortDate(_appointmentDate)}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    height: 1.45,
                                    color: AppConstants.textDark,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    const Text(
                      '4. Notes (Optional)',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppConstants.deepPurple,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _notesController,
                      maxLines: 3,
                      style: const TextStyle(fontSize: 17),
                      decoration: const InputDecoration(
                        labelText: 'Preparation / Reports to Bring',
                        hintText: 'e.g., Fasting blood test, bring old reports',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 30),

                    SizedBox(
                      width: double.infinity,
                      height: 60,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _saveCheckup,
                        icon: _isSaving
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Icon(Icons.save_rounded, size: 26),
                        label: Text(
                          _isSaving
                              ? 'Saving...'
                              : (_isEditing ? 'Update Checkup' : 'Save Checkup'),
                          style: const TextStyle(fontSize: 19),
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
    );
  }

  Future<void> _pickDate() async {
    final today = AppDateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _appointmentDate.isBefore(today) ? today : _appointmentDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() => _appointmentDate = AppDateUtils.dateOnly(picked));
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _appointmentTime,
    );
    if (picked != null) {
      setState(() => _appointmentTime = picked);
    }
  }

  Future<void> _saveCheckup() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final existing = widget.existingCheckup;
      final notes = _notesController.text.trim();
      final appointmentDateTime = DateTime(
        _appointmentDate.year,
        _appointmentDate.month,
        _appointmentDate.day,
        _appointmentTime.hour,
        _appointmentTime.minute,
      );

      final checkup = Checkup(
        id: existing?.id ?? const Uuid().v4(),
        parentName: _selectedParent,
        checkupTitle: _titleController.text.trim(),
        doctorOrHospital: _doctorController.text.trim(),
        appointmentDateTime: appointmentDateTime,
        notes: notes.isEmpty ? null : notes,
        createdAt: existing?.createdAt,
      );

      await DatabaseService.instance.saveCheckup(checkup);
      await NotificationService.instance.scheduleCheckupNotifications(checkup);

      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save checkup: $e'),
            backgroundColor: AppConstants.urgentRed,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }
}

class _PickerCard extends StatelessWidget {
  const _PickerCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: AppConstants.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppConstants.lavenderBorder, width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppConstants.lightPurple,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: AppConstants.primaryPurple, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppConstants.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppConstants.textDark,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 28,
              color: AppConstants.primaryPurple,
            ),
          ],
        ),
      ),
    );
  }
}
