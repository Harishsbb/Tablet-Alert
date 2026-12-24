import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../design_system/components/app_surface_card.dart';
import '../design_system/components/parent_profile_switcher.dart';
import '../models/checkup.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/date_utils.dart';

/// Clean Clinical Minimalism form screen to add or edit a doctor checkup.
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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(FLucideIcons.arrowLeft, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(_isEditing ? 'Edit Checkup' : 'Add Doctor Checkup'),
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
                      const Text(
                        'Parent Profile *',
                        style: AppTypography.label,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      ParentProfileSwitcher(
                        selectedParent: _selectedParent,
                        onChanged: (parent) =>
                            setState(() => _selectedParent = parent),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      const Text(
                        'Appointment Details',
                        style: AppTypography.subtitle,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _titleController,
                        textCapitalization: TextCapitalization.words,
                        style: AppTypography.bodyMedium,
                        decoration: const InputDecoration(
                          labelText: 'Checkup Title *',
                          hintText: 'e.g., Heart Checkup, Blood Sugar Review',
                          prefixIcon: Icon(
                            FLucideIcons.stethoscope,
                            size: 18,
                            color: AppColors.forestGreen,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter a checkup title';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _doctorController,
                        textCapitalization: TextCapitalization.words,
                        style: AppTypography.bodyMedium,
                        decoration: const InputDecoration(
                          labelText: 'Hospital / Doctor Name *',
                          hintText: 'e.g., Dr. Sharma - City Care Hospital',
                          prefixIcon: Icon(
                            FLucideIcons.hospital,
                            size: 18,
                            color: AppColors.forestGreen,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter doctor or hospital name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      const Text(
                        'Date & Time',
                        style: AppTypography.subtitle,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final isWide = constraints.maxWidth >= 520;
                          final dateTile = _PickerCard(
                            icon: FLucideIcons.calendar,
                            label: 'Appointment Date',
                            value: AppDateUtils.formatShortDate(
                              _appointmentDate,
                            ),
                            onTap: _pickDate,
                          );
                          final timeTile = _PickerCard(
                            icon: FLucideIcons.clock,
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
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(child: timeTile),
                              ],
                            );
                          }
                          return Column(
                            children: [
                              dateTile,
                              const SizedBox(height: AppSpacing.sm),
                              timeTile,
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: AppColors.infoBg,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusMd,
                          ),
                          border: Border.all(
                            color: AppColors.info.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              FLucideIcons.bellRing,
                              color: AppColors.info,
                              size: 18,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Automatic Checkup Reminders',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '3 days before: ${AppDateUtils.formatShortDate(threeDaysBefore)}\n'
                                    '1 day before: ${AppDateUtils.formatShortDate(oneDayBefore)}\n'
                                    'Appointment day: ${AppDateUtils.formatShortDate(_appointmentDate)}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      height: 1.45,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      TextFormField(
                        controller: _notesController,
                        maxLines: 3,
                        style: AppTypography.body,
                        decoration: const InputDecoration(
                          labelText: 'Preparation / Notes (Optional)',
                          hintText: 'e.g., Fasting blood test, bring old reports',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xl),

                      SizedBox(
                        width: double.infinity,
                        height: AppSpacing.buttonHeightLg,
                        child: ElevatedButton.icon(
                          onPressed: _isSaving ? null : _saveCheckup,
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
                                      ? 'Update Checkup'
                                      : 'Save Checkup'),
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
            backgroundColor: AppColors.error,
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
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSpacing.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.limeTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppColors.forestGreen, size: 18),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppTypography.label),
                  const SizedBox(height: 1),
                  Text(
                    value,
                    style: AppTypography.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              FLucideIcons.chevronRight,
              size: 18,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
