import 'package:flutter/foundation.dart';
import 'package:forui/forui.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/components/accessible_empty_state.dart';
import '../design_system/components/daily_medication_summary.dart';
import '../design_system/components/forest_page_header.dart';
import '../design_system/components/grouped_list_container.dart';
import '../design_system/components/organic_patterns.dart';
import '../design_system/components/parent_profile_switcher.dart';
import '../design_system/components/patient_identity_pill.dart';
import '../design_system/components/prescription_document_card.dart';
import '../design_system/components/refill_countdown_card.dart';
import '../design_system/components/reminder_timeline_item.dart';
import '../design_system/components/responsive_bottom_nav.dart';
import '../design_system/motion/app_motion.dart';
import '../models/checkup.dart';
import '../models/medicine.dart';
import '../services/data_transfer_service.dart';
import '../services/database_service.dart';
import '../services/image_service.dart';
import '../services/notification_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';
import '../widgets/checkup_card.dart';
import '../widgets/medicine_card.dart';
import 'add_checkup_screen.dart';
import 'add_medicine_screen.dart';
import 'medicine_details_screen.dart';
import 'prescription_view_screen.dart';

/// Main application shell featuring Editorial Clinical Minimalism:
/// - Light, refined bottom navigation on phones/tablets
/// - Light hairline side navigation rail on wide displays (>= 960px)
/// - Visual surface hierarchy: open canvas, hairline grouped lists, and a
///   single Forest-green focal anchor for the next upcoming dose.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  String _selectedParent = AppConstants.parentMom;
  int _navIndex = 0;
  String _medFilter = 'All';
  String _reminderFilter = 'All';
  DateTime _now = DateTime.now();
  bool _notificationsEnabled = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncNotificationState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() => _now = DateTime.now());
      _rescheduleOnResume();
    }
  }

  Future<void> _syncNotificationState() async {
    await NotificationService.instance.refreshPermissionStatus();
    if (mounted) {
      setState(() {
        _notificationsEnabled =
            NotificationService.instance.notificationsGranted;
      });
    }
  }

  Future<void> _rescheduleOnResume() async {
    final db = DatabaseService.instance;
    if (!db.isInitialized) return;
    await NotificationService.instance.rescheduleAllNotifications(
      medicines: db.getAllMedicines(),
      checkups: db.getAllCheckups(),
    );
    await _syncNotificationState();
  }

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService.instance;
    final listenable = Listenable.merge([
      db.medicinesBox.listenable(),
      db.historyBox.listenable(),
      db.checkupsBox.listenable(),
      db.settingsBox.listenable(),
    ]);

    return LayoutBuilder(
      builder: (context, constraints) {
        final useSideRail =
            constraints.maxWidth >= AppSpacing.desktopBreakpoint;

        final content = AnimatedBuilder(
          animation: listenable,
          builder: (context, _) {
            final Widget tabView;
            switch (_navIndex) {
              case 1:
                tabView = KeyedSubtree(
                  key: const ValueKey('tab_medications'),
                  child: _buildMedicationsTab(db),
                );
                break;
              case 2:
                tabView = KeyedSubtree(
                  key: const ValueKey('tab_checkups'),
                  child: _buildCheckupsTab(db),
                );
                break;
              case 3:
                tabView = KeyedSubtree(
                  key: const ValueKey('tab_reminders'),
                  child: _buildRemindersTab(db),
                );
                break;
              case 4:
                tabView = KeyedSubtree(
                  key: const ValueKey('tab_profile'),
                  child: _buildProfileTab(db),
                );
                break;
              case 0:
              default:
                tabView = KeyedSubtree(
                  key: const ValueKey('tab_home'),
                  child: _buildHomeDashboardTab(db),
                );
            }

            final tabDur = AppMotion.duration(context, AppMotion.fast);
            if (tabDur == Duration.zero) return tabView;
            return AnimatedSwitcher(
              duration: tabDur,
              switchInCurve: AppMotion.easeStandard,
              switchOutCurve: Curves.easeInCubic,
              child: tabView,
            );
          },
        );

        if (useSideRail) {
          return Scaffold(
            backgroundColor: AppColors.background,
            body: Row(
              children: [
                AppSideNavRail(
                  selectedIndex: _navIndex,
                  onSelect: (index) => setState(() => _navIndex = index),
                ),
                Expanded(child: content),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          extendBody: true,
          body: content,
          bottomNavigationBar: FloatingBottomNavBar(
            selectedIndex: _navIndex,
            onSelect: (index) => setState(() => _navIndex = index),
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 0: Home Care Plan Dashboard
  // ---------------------------------------------------------------------------

  Widget _buildHomeDashboardTab(DatabaseService db) {
    final today = AppDateUtils.dateOnly(_now);
    final todaysMedicines = db.getScheduledMedicinesForParent(
      _selectedParent,
      date: today,
    );
    final allParentMedicines = db.getMedicinesForParent(_selectedParent);
    final endingSoonMedicines = allParentMedicines.where((m) {
      final days = AppDateUtils.remainingDays(m.endDate, fromDate: today);
      return m.isActive && days >= 0 && days <= 5;
    }).toList()
      ..sort((a, b) => a.endDate.compareTo(b.endDate));

    final totalDoses = db.getTotalDosesCount(_selectedParent, date: today);
    final upcomingCheckups = db.getUpcomingCheckupsForParent(
      _selectedParent,
      from: _now,
    );
    final nextCheckup = upcomingCheckups.isNotEmpty
        ? upcomingCheckups.first
        : null;
    final rxPages = db
        .getParentPrescriptionPaths(_selectedParent)
        .where((p) => ImageService.instance.imageExists(p))
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 108),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildCompactHeader(),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxContentWidth,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_notificationsEnabled) ...[
                      _buildPermissionBanner(),
                      const SizedBox(height: AppSpacing.sm),
                    ],

                  // Coordinated atomic patient transition for ALL dashboard data
                  PatientContentTransition(
                    patientKey: _selectedParent,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide =
                            constraints.maxWidth >=
                            AppSpacing.tabletBreakpoint + 80;

                        final primaryColumn = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SubtleEntrance(
                              child: DailyMedicationSummary(
                                parentName: _selectedParent,
                                todaysMedicines: todaysMedicines,
                                totalDosesCount: totalDoses,
                                now: _now,
                                onTapMedicine: _openMedicineDetails,
                                onViewAll: () => setState(() => _navIndex = 1),
                                onAddMedicine: _openAddMedicine,
                                onToggleSlot: _handleToggleDoseSlot,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            SubtleEntrance(
                              delay: AppMotion.staggerStep,
                              child: RefillCountdownCard(
                                endingSoon: endingSoonMedicines,
                                referenceDate: today,
                                onTapMedicine: _openMedicineDetails,
                                onViewAll: () => setState(() {
                                  _reminderFilter = 'Expiry';
                                  _navIndex = 3;
                                }),
                              ),
                            ),
                          ],
                        );

                        final secondaryColumn = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SubtleEntrance(
                              delay: AppMotion.staggerStep * 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const SectionEyebrow(
                                    label: 'Upcoming checkup',
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  _NextCheckupRow(
                                    checkup: nextCheckup,
                                    parentName: _selectedParent,
                                    referenceDate: _now,
                                    onTap: () => nextCheckup != null
                                        ? _openEditCheckup(nextCheckup)
                                        : _openAddCheckup(),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            SubtleEntrance(
                              delay: AppMotion.staggerStep * 3,
                              child: PrescriptionDocumentCard(
                                parentName: _selectedParent,
                                pagePaths: rxPages,
                                onViewPage: (index) =>
                                    _openParentPrescriptionViewer(
                                      rxPages,
                                      initialIndex: index,
                                    ),
                                onAddFromGallery: () =>
                                    _addPrescriptionPages(source: 'gallery'),
                                onAddFromCamera: () =>
                                    _addPrescriptionPages(source: 'camera'),
                                onAddPdf: () =>
                                    _addPrescriptionPages(source: 'pdf'),
                                onShowAddSheet: _showAddPrescriptionPageSheet,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            const SectionEyebrow(label: 'Quick actions'),
                            const SizedBox(height: AppSpacing.xs),
                            PressScale(
                              child: SizedBox(
                                height: AppSpacing.buttonHeight,
                                child: ElevatedButton.icon(
                                  onPressed: _showAddOptionsSheet,
                                  icon: const Icon(FLucideIcons.plus, size: 18),
                                  label: const Text('Add Medicine / Checkup'),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Wrap(
                              spacing: AppSpacing.xs,
                              runSpacing: AppSpacing.xs,
                              children: [
                                FButton(
                                  variant: .outline,
                                  size: .sm,
                                  onPress: _triggerTestNotification,
                                  prefix: const Icon(
                                    FLucideIcons.bellRing,
                                    size: 14,
                                  ),
                                  child: const Text('Test Notification'),
                                ),
                                FButton(
                                  variant: .outline,
                                  size: .sm,
                                  onPress: _showDataAndPdfSheet,
                                  prefix: const Icon(
                                    FLucideIcons.fileText,
                                    size: 14,
                                  ),
                                  child: const Text('PDF / Backup Data'),
                                ),
                              ],
                            ),
                          ],
                        );

                        if (isWide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 11, child: primaryColumn),
                              const SizedBox(width: AppSpacing.xl),
                              Expanded(flex: 9, child: secondaryColumn),
                            ],
                          );
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            primaryColumn,
                            const SizedBox(height: AppSpacing.lg),
                            secondaryColumn,
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          ),
        ],
      ),
    );
  }

  /// Signature Organic Clinical Minimalism header: Forest Green canvas with
  /// subtle geometric capsule SVG artwork, compact greeting, and prominent
  /// animated Mom/Dad patient switcher.
  Widget _buildCompactHeader() {
    final topInset = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.forestGreen,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(AppSpacing.radiusHeader),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          const Positioned(
            right: -18,
            top: -12,
            child: OrganicCornerPattern(
              assetPath: AppSvgAssets.patternDark,
              width: 240,
              opacity: 0.95,
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              topInset + 14,
              AppSpacing.md,
              16,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxContentWidth,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isInline = constraints.maxWidth >= 580;

                    final greetingBlock = Row(
                      children: [
                        if (constraints.maxWidth <
                            AppSpacing.desktopBreakpoint) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset(
                              AppConstants.appLogoAsset,
                              width: 36,
                              height: 36,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 11),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppDateUtils.greetingForTime(_now),
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textOnDark,
                                  letterSpacing: -0.4,
                                  height: 1.18,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              PatientContentTransition(
                                patientKey: 'subtitle_$_selectedParent',
                                offsetY: 3,
                                child: Text(
                                  "$_selectedParent's care plan · ${AppDateUtils.formatChipDate(_now)}",
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textOnDarkMuted,
                                    fontFeatures: [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );

                    final switcher = ParentProfileSwitcher(
                      selectedParent: _selectedParent,
                      compact: isInline,
                      darkSurface: true,
                      onChanged: (parent) =>
                          setState(() => _selectedParent = parent),
                    );

                    final iconActions = Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _QuietHeaderIcon(
                          icon: FLucideIcons.bell,
                          tooltip: 'Send Test Notification',
                          darkSurface: true,
                          onTap: _triggerTestNotification,
                        ),
                        const SizedBox(width: 6),
                        _QuietHeaderIcon(
                          icon: FLucideIcons.settings,
                          tooltip: 'Profile & Settings',
                          darkSurface: true,
                          onTap: () => setState(() => _navIndex = 4),
                        ),
                      ],
                    );

                    if (isInline) {
                      return Row(
                        children: [
                          Expanded(child: greetingBlock),
                          const SizedBox(width: AppSpacing.sm),
                          switcher,
                          const SizedBox(width: AppSpacing.xs),
                          iconActions,
                        ],
                      );
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: greetingBlock),
                            iconActions,
                          ],
                        ),
                        const SizedBox(height: 12),
                        switcher,
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 1: Medications
  // ---------------------------------------------------------------------------

  Widget _buildMedicationsTab(DatabaseService db) {
    final today = AppDateUtils.dateOnly(_now);
    final allMeds = db.getMedicinesForParent(_selectedParent);
    final filtered = allMeds.where((m) {
      if (_medFilter == 'Today') {
        return AppDateUtils.isMedicineScheduledOnDate(m, today);
      }
      if (_medFilter == 'Ending Soon') {
        final days = AppDateUtils.remainingDays(m.endDate, fromDate: today);
        return m.isActive && days >= 0 && days <= 5;
      }
      return true;
    }).toList();

    return Column(
      children: [
        ForestPageHeader(
          title: 'Medications',
          subtitle: '${allMeds.length} medicines · $_selectedParent',
          trailing: FButton(
            size: .sm,
            onPress: _openAddMedicine,
            prefix: const Icon(FLucideIcons.plus, size: 15),
            child: const Text('Add'),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              108,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxListWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ParentProfileSwitcher(
                      selectedParent: _selectedParent,
                      onChanged: (parent) =>
                          setState(() => _selectedParent = parent),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _SegmentedFilterRow(
                      options: const ['All', 'Today', 'Ending Soon'],
                      selected: _medFilter,
                      onSelect: (f) => setState(() => _medFilter = f),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    PatientContentTransition(
                      patientKey: '${_selectedParent}_$_medFilter',
                      child: filtered.isEmpty
                          ? AccessibleEmptyState(
                              icon: FLucideIcons.pill,
                              illustrationAsset: AppSvgAssets.emptyMeds,
                              title: 'No matching medicines for $_selectedParent',
                              subtitle:
                                  'Add a medicine with Morning, Evening, or Night timings.',
                              actionLabel: 'Add Medicine',
                              onAction: _openAddMedicine,
                            )
                          : GroupedListContainer(
                              children: filtered.map((med) {
                                final effectiveRxPages = db
                                    .getEffectivePrescriptionPaths(med)
                                    .where(
                                      (p) => ImageService.instance.imageExists(p),
                                    )
                                    .toList();
                                return MedicineCard(
                                  medicine: med,
                                  referenceDate: _now,
                                  grouped: true,
                                  onTapDetails: () => _openMedicineDetails(med),
                                  onViewPrescription: effectiveRxPages.isEmpty
                                      ? null
                                      : () => _openPrescriptionPaths(
                                            effectiveRxPages,
                                            "$_selectedParent's Prescription",
                                          ),
                                );
                              }).toList(),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 2: Doctor Checkups
  // ---------------------------------------------------------------------------

  Widget _buildCheckupsTab(DatabaseService db) {
    final allCheckups = db.getCheckupsForParent(_selectedParent);
    final upcoming = allCheckups
        .where(
          (c) =>
              AppDateUtils.dateOnly(c.appointmentDateTime).compareTo(
                AppDateUtils.dateOnly(_now),
              ) >=
              0,
        )
        .toList()
      ..sort((a, b) => a.appointmentDateTime.compareTo(b.appointmentDateTime));
    final past = allCheckups
        .where(
          (c) =>
              AppDateUtils.dateOnly(c.appointmentDateTime).compareTo(
                AppDateUtils.dateOnly(_now),
              ) <
              0,
        )
        .toList()
      ..sort((a, b) => b.appointmentDateTime.compareTo(a.appointmentDateTime));

    return Column(
      children: [
        ForestPageHeader(
          title: 'Doctor Checkups',
          subtitle: '${upcoming.length} upcoming · $_selectedParent',
          trailing: FButton(
            size: .sm,
            onPress: _openAddCheckup,
            prefix: const Icon(FLucideIcons.plus, size: 15),
            child: const Text('Add'),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              108,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxListWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ParentProfileSwitcher(
                      selectedParent: _selectedParent,
                      onChanged: (parent) =>
                          setState(() => _selectedParent = parent),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    PatientContentTransition(
                      patientKey: 'checkups_$_selectedParent',
                      child: allCheckups.isEmpty
                          ? AccessibleEmptyState(
                              icon: FLucideIcons.calendarDays,
                              illustrationAsset: AppSvgAssets.emptyCheckups,
                              title: 'No doctor checkups for $_selectedParent',
                              subtitle:
                                  'Add an appointment for automatic 3-day, 1-day, and same-day reminders.',
                              actionLabel: 'Add Checkup',
                              onAction: _openAddCheckup,
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (upcoming.isNotEmpty) ...[
                                  const SectionEyebrow(label: 'Upcoming'),
                                  const SizedBox(height: AppSpacing.xs),
                                  ...upcoming.map(
                                    (c) => CheckupCard(
                                      checkup: c,
                                      referenceDate: _now,
                                      onEdit: () => _openEditCheckup(c),
                                      onDelete: () => _confirmDeleteCheckup(c),
                                    ),
                                  ),
                                ],
                                if (past.isNotEmpty) ...[
                                  const SizedBox(height: AppSpacing.md),
                                  const SectionEyebrow(
                                    label: 'Past appointments',
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  ...past.map(
                                    (c) => CheckupCard(
                                      checkup: c,
                                      referenceDate: _now,
                                      onEdit: () => _openEditCheckup(c),
                                      onDelete: () => _confirmDeleteCheckup(c),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 3: Reminders
  // ---------------------------------------------------------------------------

  Widget _buildRemindersTab(DatabaseService db) {
    final medicines = db.getAllMedicines();
    final checkups = db.getAllCheckups();
    final alerts = <_ReminderAlertItem>[];

    for (final med in medicines) {
      if (_reminderFilter == 'All' || _reminderFilter == 'Expiry') {
        final endSpecs = NotificationService.buildMedicineEndDateSpecs(
          med,
          now: _now,
        );
        for (final spec in endSpecs) {
          final daysLeft = AppDateUtils.remainingDays(
            med.endDate,
            fromDate: spec.scheduledAt,
          );
          final countdownText = daysLeft == 0
              ? 'Medicine ends today!'
              : daysLeft == 1
              ? 'Only 1 day left!'
              : 'Only $daysLeft days left!';

          alerts.add(
            _ReminderAlertItem(
              kind: 'Expiry',
              title: '${med.medicineName} (${med.parentName})',
              subtitle: countdownText,
              scheduledAt: spec.scheduledAt,
              isUrgent: true,
              onTap: () => _openMedicineDetails(med),
            ),
          );
        }
      }

      if (_reminderFilter == 'All' || _reminderFilter == 'Medicine') {
        final doseSpecs = NotificationService.buildMedicineDoseSpecs(
          med,
          now: _now,
        ).take(4);
        for (final spec in doseSpecs) {
          alerts.add(
            _ReminderAlertItem(
              kind: 'Medicine',
              title: '${med.medicineName} (${med.parentName})',
              subtitle:
                  '${spec.title.split(' ').first} · ${med.dosage} at ${AppDateUtils.formatTime(spec.scheduledAt.hour, spec.scheduledAt.minute)}',
              scheduledAt: spec.scheduledAt,
              isUrgent: false,
              onTap: () => _openMedicineDetails(med),
            ),
          );
        }
      }
    }

    if (_reminderFilter == 'All' || _reminderFilter == 'Checkup') {
      for (final checkup in checkups) {
        final checkupSpecs = NotificationService.buildCheckupReminderSpecs(
          checkup,
          now: _now,
        );
        for (final spec in checkupSpecs) {
          alerts.add(
            _ReminderAlertItem(
              kind: 'Checkup',
              title: '${checkup.checkupTitle} (${checkup.parentName})',
              subtitle:
                  '${checkup.doctorOrHospital} · ${AppDateUtils.formatDateTime(checkup.appointmentDateTime)}',
              scheduledAt: spec.scheduledAt,
              isUrgent: false,
              onTap: () => _openEditCheckup(checkup),
            ),
          );
        }
      }
    }

    alerts.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));

    final todayAlerts = alerts
        .where((a) => AppDateUtils.isSameDay(a.scheduledAt, _now))
        .toList();
    final upcomingAlerts = alerts
        .where((a) => !AppDateUtils.isSameDay(a.scheduledAt, _now))
        .toList();

    return Column(
      children: [
        ForestPageHeader(
          title: 'Medicine Reminders',
          subtitle: '${alerts.length} scheduled alerts',
          trailing: FButton(
            variant: .outline,
            size: .sm,
            onPress: _triggerTestNotification,
            prefix: const Icon(FLucideIcons.bellRing, size: 14),
            child: const Text('Test'),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              108,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxListWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SegmentedFilterRow(
                      options: const ['All', 'Medicine', 'Expiry', 'Checkup'],
                      selected: _reminderFilter,
                      onSelect: (f) => setState(() => _reminderFilter = f),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const SectionEyebrow(label: 'Upcoming Alerts'),
                    const SizedBox(height: AppSpacing.xs),
                    if (alerts.isEmpty)
                      const AccessibleEmptyState(
                        icon: FLucideIcons.bellOff,
                        illustrationAsset: AppSvgAssets.emptyReminders,
                        title: 'No upcoming alerts',
                        subtitle:
                            'Add medicines or doctor checkups, or tap "Test" above to verify notifications.',
                      )
                    else ...[
                      if (todayAlerts.isNotEmpty) ...[
                        GroupedListContainer(
                          children: todayAlerts
                              .map(
                                (alert) => ReminderTimelineItem(
                                  kind: alert.kind,
                                  title: alert.title,
                                  subtitle: alert.subtitle,
                                  dateLabel: 'Today',
                                  isUrgent: alert.isUrgent,
                                  isToday: true,
                                  onTap: alert.onTap,
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (upcomingAlerts.isNotEmpty) ...[
                        const SectionEyebrow(label: 'Coming up'),
                        const SizedBox(height: AppSpacing.xs),
                        GroupedListContainer(
                          children: upcomingAlerts
                              .map(
                                (alert) => ReminderTimelineItem(
                                  kind: alert.kind,
                                  title: alert.title,
                                  subtitle: alert.subtitle,
                                  dateLabel: AppDateUtils.relativeReminderDate(
                                    alert.scheduledAt,
                                    fromDate: _now,
                                  ),
                                  isUrgent: alert.isUrgent,
                                  isToday: false,
                                  onTap: alert.onTap,
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 4: Profile & Settings (Clean iOS/Linear-style grouped list)
  // ---------------------------------------------------------------------------

  Widget _buildProfileTab(DatabaseService db) {
    final today = AppDateUtils.dateOnly(_now);
    return Column(
      children: [
        const ForestPageHeader(
          title: 'Profiles & Settings',
          subtitle: 'Notifications, backups & offline storage',
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              108,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxListWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SectionEyebrow(label: 'Patient profiles'),
                    const SizedBox(height: AppSpacing.xs),
                    GroupedListContainer(
                      children: AppConstants.parents.map((parent) {
                        final totalMeds = db
                            .getMedicinesForParent(parent)
                            .length;
                        final todaysMeds = db
                            .getScheduledMedicinesForParent(parent, date: today)
                            .length;
                        final checkups = db
                            .getUpcomingCheckupsForParent(parent, from: _now)
                            .length;
                        final hasRx =
                            db.getParentPrescriptionPath(parent) != null;
                        final avatarAsset = parent == AppConstants.parentMom
                            ? AppConstants.momAvatarAsset
                            : AppConstants.dadAvatarAsset;

                        return InkWell(
                          onTap: () => setState(() {
                            _selectedParent = parent;
                            _navIndex = 0;
                          }),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: 14,
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 22,
                                  backgroundColor: AppColors.surfaceMuted,
                                  backgroundImage: AssetImage(avatarAsset),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        parent,
                                        style: AppTypography.subtitle,
                                      ),
                                      Text(
                                        '$totalMeds meds · $todaysMeds today · $checkups checkups · ${hasRx ? 'Rx saved' : 'No Rx'}',
                                        style: AppTypography.bodyMuted.copyWith(
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  FLucideIcons.chevronRight,
                                  size: 16,
                                  color: AppColors.textDisabled,
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    const SectionEyebrow(label: 'Notifications'),
                    const SizedBox(height: AppSpacing.xs),
                    GroupedListContainer(
                      children: [
                        _SettingsRow(
                          icon: _notificationsEnabled
                              ? FLucideIcons.bellRing
                              : FLucideIcons.bellOff,
                          iconColor: _notificationsEnabled
                              ? AppColors.success
                              : AppColors.warning,
                          title: 'Send test notification',
                          subtitle: _notificationsEnabled
                              ? 'Enabled for doses, refills & checkups'
                              : 'Permission required for reminders',
                          onTap: _triggerTestNotification,
                        ),
                        _SettingsRow(
                          icon: FLucideIcons.shieldCheck,
                          title: 'Allow notification permissions',
                          subtitle: 'Enable exact alarms on Android',
                          onTap: () async {
                            await NotificationService.instance
                                .requestPermissions(requestExactAlarms: true);
                            await _rescheduleOnResume();
                          },
                        ),
                        _SettingsRow(
                          icon: FLucideIcons.refreshCw,
                          title: 'Refresh active reminders',
                          subtitle: 'Reschedule all medicine & checkup alerts',
                          onTap: () async {
                            await _rescheduleOnResume();
                            _showStatusSnack('All active reminders refreshed.');
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    const SectionEyebrow(label: 'PDF reports & backup'),
                    const SizedBox(height: AppSpacing.xs),
                    GroupedListContainer(
                      children: [
                        _SettingsRow(
                          icon: FLucideIcons.share2,
                          title: 'Share PDF health report',
                          subtitle:
                              'Send medicines, checkups & prescriptions via WhatsApp or Email',
                          onTap: _sharePdfWithScopePrompt,
                        ),
                        _SettingsRow(
                          icon: FLucideIcons.fileText,
                          title: 'Download PDF health report',
                          subtitle: 'Save a printable PDF report locally',
                          onTap: _downloadPdfWithScopePrompt,
                        ),
                        _SettingsRow(
                          icon: FLucideIcons.download,
                          title: 'Download offline backup (.json)',
                          subtitle: 'Export all records & prescriptions',
                          onTap: _downloadBackupData,
                        ),
                        _SettingsRow(
                          icon: FLucideIcons.upload,
                          title: 'Restore backup (.json / .pdf)',
                          subtitle: 'Import from a Tablet Alert backup or PDF',
                          onTap: _restoreBackupData,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 4),
                      child: Row(
                        children: [
                          Icon(
                            FLucideIcons.shieldCheck,
                            size: 14,
                            color: AppColors.textSecondary,
                          ),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Tablet Alert is 100% offline. All records stay privately on this device with no cloud accounts or tracking.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPermissionBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: AppColors.warningBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: const Border(
          left: BorderSide(color: AppColors.warning, width: 3.5),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            FLucideIcons.bellOff,
            size: 17,
            color: AppColors.warning,
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Enable notification permission so reminders alert on time.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          FButton(
            size: .sm,
            onPress: () async {
              await NotificationService.instance.requestPermissions(
                requestExactAlarms: true,
              );
              await _rescheduleOnResume();
            },
            child: const Text('Enable'),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Actions & Navigation (100% preserved existing workflows)
  // ---------------------------------------------------------------------------

  Future<void> _triggerTestNotification() async {
    if (kIsWeb) {
      _showStatusSnack(
        'Web preview active — install Android APK for background reminders & alarms.',
      );
      return;
    }
    final ok = await NotificationService.instance.showTestNotification(
      parentName: _selectedParent,
    );
    await _syncNotificationState();
    if (!mounted) return;
    _showStatusSnack(
      ok
          ? 'Test notification sent! Check your notification shade.'
          : 'Notification permission is blocked. Please allow notifications in Settings.',
      isError: !ok,
    );
  }

  Future<List<String>> _addPrescriptionPages({required String source}) async {
    try {
      final List<String> newPaths;
      if (source == 'pdf') {
        final pdfResult = await ImageService.instance
            .pickPdfPrescriptionWithBytes();
        if (pdfResult == null) {
          return DatabaseService.instance.getParentPrescriptionPaths(
            _selectedParent,
          );
        }

        final embeddedJson = DataTransferService.instance
            .extractBackupBytesFromPdf(pdfResult.bytes);
        if (embeddedJson != null) {
          await ImageService.instance.deleteLocalImage(pdfResult.savedPath);
          final summary = await DataTransferService.instance
              .restoreFromBackupBytes(embeddedJson);
          _switchToPopulatedParentIfEmpty();
          _showStatusSnack(
            'Imported ${summary.medicinesRestored} tablets & '
            '${summary.checkupsRestored} checkups from backup PDF!',
          );
          return DatabaseService.instance.getParentPrescriptionPaths(
            _selectedParent,
          );
        }

        newPaths = [pdfResult.savedPath];
      } else if (source == 'camera') {
        newPaths = [?await ImageService.instance.captureFromCamera()];
      } else {
        newPaths = await ImageService.instance.pickMultipleFromGallery();
      }
      if (newPaths.isEmpty) {
        return DatabaseService.instance.getParentPrescriptionPaths(
          _selectedParent,
        );
      }

      await DatabaseService.instance.addParentPrescriptionPages(
        _selectedParent,
        newPaths,
      );

      _showStatusSnack(
        source == 'pdf'
            ? "PDF prescription saved for $_selectedParent!"
            : newPaths.length > 1
            ? "Added ${newPaths.length} prescription pages for $_selectedParent!"
            : "Prescription page added for $_selectedParent!",
      );
      return DatabaseService.instance.getParentPrescriptionPaths(
        _selectedParent,
      );
    } catch (e) {
      _showStatusSnack('Could not upload prescription: $e', isError: true);
      return DatabaseService.instance.getParentPrescriptionPaths(
        _selectedParent,
      );
    }
  }

  Future<List<String>> _promptAddPrescriptionPage() async {
    final source = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Add Prescription for $_selectedParent",
                style: AppTypography.headline,
              ),
              const SizedBox(height: AppSpacing.md),
              GroupedListContainer(
                children: [
                  _SettingsRow(
                    icon: FLucideIcons.image,
                    title: 'Choose from Gallery',
                    subtitle: 'Select one or more prescription photos',
                    onTap: () => Navigator.pop(ctx, 'gallery'),
                  ),
                  _SettingsRow(
                    icon: FLucideIcons.camera,
                    title: 'Take Photo with Camera',
                    subtitle: 'Capture a crisp prescription page',
                    onTap: () => Navigator.pop(ctx, 'camera'),
                  ),
                  _SettingsRow(
                    icon: FLucideIcons.fileUp,
                    iconColor: AppColors.error,
                    title: 'Insert PDF Prescription',
                    subtitle: 'Attach an existing PDF document or report',
                    onTap: () => Navigator.pop(ctx, 'pdf'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (source == 'gallery' || source == 'camera' || source == 'pdf') {
      return _addPrescriptionPages(source: source!);
    }
    return DatabaseService.instance.getParentPrescriptionPaths(_selectedParent);
  }

  void _showAddPrescriptionPageSheet() => _promptAddPrescriptionPage();

  Future<List<String>> _replacePrescriptionPageAt(int index) async {
    final source = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Replace Page ${index + 1} ($_selectedParent)",
                style: AppTypography.headline,
              ),
              const SizedBox(height: AppSpacing.md),
              GroupedListContainer(
                children: [
                  _SettingsRow(
                    icon: FLucideIcons.image,
                    title: 'Choose from Gallery',
                    subtitle: 'Pick a replacement photo',
                    onTap: () => Navigator.pop(ctx, 'gallery'),
                  ),
                  _SettingsRow(
                    icon: FLucideIcons.camera,
                    title: 'Take Photo with Camera',
                    subtitle: 'Capture a new page photo',
                    onTap: () => Navigator.pop(ctx, 'camera'),
                  ),
                  _SettingsRow(
                    icon: FLucideIcons.fileUp,
                    iconColor: AppColors.error,
                    title: 'Insert PDF Prescription',
                    subtitle: 'Replace with a PDF document',
                    onTap: () => Navigator.pop(ctx, 'pdf'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    final db = DatabaseService.instance;
    if (source == null) {
      return db.getParentPrescriptionPaths(_selectedParent);
    }
    try {
      final String? newPath;
      if (source == 'camera') {
        newPath = await ImageService.instance.captureFromCamera();
      } else if (source == 'pdf') {
        final pdfResult = await ImageService.instance
            .pickPdfPrescriptionWithBytes();
        if (pdfResult == null) {
          return db.getParentPrescriptionPaths(_selectedParent);
        }
        final embeddedJson = DataTransferService.instance
            .extractBackupBytesFromPdf(pdfResult.bytes);
        if (embeddedJson != null) {
          await ImageService.instance.deleteLocalImage(pdfResult.savedPath);
          final summary = await DataTransferService.instance
              .restoreFromBackupBytes(embeddedJson);
          _switchToPopulatedParentIfEmpty();
          _showStatusSnack(
            'Imported ${summary.medicinesRestored} tablets & '
            '${summary.checkupsRestored} checkups from backup PDF!',
          );
          return db.getParentPrescriptionPaths(_selectedParent);
        }
        newPath = pdfResult.savedPath;
      } else {
        newPath = await ImageService.instance.pickFromGallery();
      }
      if (newPath != null) {
        final oldPath = await db.replaceParentPrescriptionPage(
          _selectedParent,
          index,
          newPath,
        );
        if (oldPath != null && oldPath != newPath) {
          await ImageService.instance.deleteLocalImage(oldPath);
        }
      }
    } catch (e) {
      _showStatusSnack('Could not replace page: $e', isError: true);
    }
    return db.getParentPrescriptionPaths(_selectedParent);
  }

  void _showDataAndPdfSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Download & Share Data', style: AppTypography.headline),
              const SizedBox(height: AppSpacing.md),
              GroupedListContainer(
                children: [
                  _SettingsRow(
                    icon: FLucideIcons.share2,
                    title: 'Share Health Report (PDF)',
                    subtitle: 'Send via WhatsApp or Email',
                    onTap: () {
                      Navigator.pop(ctx);
                      _sharePdfWithScopePrompt();
                    },
                  ),
                  _SettingsRow(
                    icon: FLucideIcons.fileText,
                    title: 'Download Health Report (PDF)',
                    subtitle: 'Save printable PDF locally',
                    onTap: () {
                      Navigator.pop(ctx);
                      _downloadPdfWithScopePrompt();
                    },
                  ),
                  _SettingsRow(
                    icon: FLucideIcons.download,
                    title: 'Download Offline Backup (.json)',
                    subtitle: 'All medicines, checkups & prescriptions',
                    onTap: () {
                      Navigator.pop(ctx);
                      _downloadBackupData();
                    },
                  ),
                  _SettingsRow(
                    icon: FLucideIcons.upload,
                    title: 'Restore from Backup (.json / .pdf)',
                    subtitle: 'Import records automatically',
                    onTap: () {
                      Navigator.pop(ctx);
                      _restoreBackupData();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<String?> _pickPdfReportScope() async {
    return showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Select Report Scope', style: AppTypography.headline),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'ALL'),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Both Mom & Dad', style: AppTypography.subtitle),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, AppConstants.parentMom),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Mom Only', style: AppTypography.bodyMedium),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, AppConstants.parentDad),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Dad Only', style: AppTypography.bodyMedium),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _sharePdfWithScopePrompt() async {
    final choice = await _pickPdfReportScope();
    if (choice == null) return;
    final filter = choice == 'ALL' ? null : choice;
    try {
      await DataTransferService.instance.sharePdfReport(parentFilter: filter);
    } catch (e) {
      _showStatusSnack('Could not share PDF report: $e', isError: true);
    }
  }

  Future<void> _downloadPdfWithScopePrompt() async {
    final choice = await _pickPdfReportScope();
    if (choice == null) return;
    final filter = choice == 'ALL' ? null : choice;
    try {
      final uri = await DataTransferService.instance.downloadPdfReport(
        parentFilter: filter,
      );
      if (uri != null) {
        _showStatusSnack('PDF report saved successfully!');
      }
    } catch (e) {
      _showStatusSnack('Could not save PDF report: $e', isError: true);
    }
  }

  Future<void> _downloadBackupData() async {
    try {
      final uri = await DataTransferService.instance.downloadBackup();
      if (uri != null) {
        _showStatusSnack('Offline backup downloaded successfully!');
      }
    } catch (e) {
      _showStatusSnack('Could not download backup: $e', isError: true);
    }
  }

  void _switchToPopulatedParentIfEmpty() {
    final db = DatabaseService.instance;
    final today = AppDateUtils.dateOnly(DateTime.now());
    if (!mounted) return;
    setState(() {
      _now = DateTime.now();
      final currentMeds = db.getScheduledMedicinesForParent(
        _selectedParent,
        date: today,
      );
      final currentCheckups = db.getUpcomingCheckupsForParent(
        _selectedParent,
        from: _now,
      );
      if (currentMeds.isEmpty && currentCheckups.isEmpty) {
        final other = _selectedParent == AppConstants.parentMom
            ? AppConstants.parentDad
            : AppConstants.parentMom;
        final otherMeds = db.getScheduledMedicinesForParent(other, date: today);
        final otherCheckups = db.getUpcomingCheckupsForParent(
          other,
          from: _now,
        );
        if (otherMeds.isNotEmpty || otherCheckups.isNotEmpty) {
          _selectedParent = other;
        }
      }
    });
  }

  Future<void> _restoreBackupData() async {
    try {
      final summary = await DataTransferService.instance
          .restoreBackupFromPicker();
      if (summary == null) return;

      _switchToPopulatedParentIfEmpty();

      _showStatusSnack(
        'Restored ${summary.medicinesRestored} medicines, '
        '${summary.checkupsRestored} checkups, and '
        '${summary.prescriptionFilesRestored} prescription files!',
      );
    } catch (e) {
      _showStatusSnack('Could not restore backup: $e', isError: true);
    }
  }

  void _showStatusSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontSize: 14)),
        backgroundColor: isError ? AppColors.error : AppColors.forestGreen,
      ),
    );
  }

  Future<List<String>> _deletePrescriptionPageAt(int index) async {
    final db = DatabaseService.instance;
    final removed = await db.removeParentPrescriptionPage(
      _selectedParent,
      index,
    );
    await ImageService.instance.deleteLocalImage(removed);
    return db.getParentPrescriptionPaths(_selectedParent);
  }

  void _openParentPrescriptionViewer(
    List<String> paths, {
    int initialIndex = 0,
  }) {
    Navigator.of(context).push(
      ClinicalPageRoute<void>(
        builder: (_) => PrescriptionViewScreen(
          imagePaths: paths,
          initialIndex: initialIndex,
          title: "$_selectedParent's Prescription",
          onAddPage: _promptAddPrescriptionPage,
          onReplacePage: _replacePrescriptionPageAt,
          onDeletePage: _deletePrescriptionPageAt,
        ),
      ),
    );
  }

  void _openPrescriptionPaths(List<String> paths, String title) {
    Navigator.of(context).push(
      ClinicalPageRoute<void>(
        builder: (_) => PrescriptionViewScreen(
          imagePaths: paths,
          title: title,
        ),
      ),
    );
  }

  void _showAddOptionsSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add Reminder for $_selectedParent',
                style: AppTypography.headline,
              ),
              const SizedBox(height: AppSpacing.md),
              GroupedListContainer(
                children: [
                  _SettingsRow(
                    icon: FLucideIcons.pill,
                    title: 'Add Medicine',
                    subtitle: 'Morning, Evening, or Night timings & 6-day alerts',
                    onTap: () {
                      Navigator.pop(ctx);
                      _openAddMedicine();
                    },
                  ),
                  _SettingsRow(
                    icon: FLucideIcons.hospital,
                    title: 'Add Doctor Checkup',
                    subtitle: '3-day, 1-day & same-day reminders',
                    onTap: () {
                      Navigator.pop(ctx);
                      _openAddCheckup();
                    },
                  ),
                  _SettingsRow(
                    icon: FLucideIcons.fileUp,
                    title: 'Import PDF / Backup Data',
                    subtitle: 'Restore tablets, checkups & prescriptions',
                    onTap: () {
                      Navigator.pop(ctx);
                      _restoreBackupData();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleToggleDoseSlot(
    Medicine medicine,
    String slot,
    bool nextTaken,
  ) async {
    final today = AppDateUtils.dateOnly(_now);
    final label = slot == AppConstants.slotAfternoon ? 'Evening' : slot;
    await DatabaseService.instance.setMedicineSlotTaken(
      medicine,
      today,
      slot,
      nextTaken,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            nextTaken
                ? 'Logged ${medicine.medicineName} ($label) for ${medicine.parentName}.'
                : 'Removed logged entry for ${medicine.medicineName} ($label).',
            style: const TextStyle(fontSize: 13.5),
          ),
          backgroundColor: AppColors.forestGreen,
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Undo',
            textColor: AppColors.electricLime,
            onPressed: () {
              DatabaseService.instance.setMedicineSlotTaken(
                medicine,
                today,
                slot,
                !nextTaken,
              );
            },
          ),
        ),
      );
  }

  Future<void> _openAddMedicine() async {
    final saved = await Navigator.of(context).push<bool>(
      ClinicalPageRoute<bool>(
        builder: (_) => AddMedicineScreen(initialParent: _selectedParent),
      ),
    );
    if (saved == true) {
      _showStatusSnack('Medicine saved for $_selectedParent.');
    }
  }

  void _openMedicineDetails(Medicine medicine) {
    Navigator.of(context).push(
      ClinicalPageRoute<void>(
        builder: (_) => MedicineDetailsScreen(medicineId: medicine.id),
      ),
    );
  }

  Future<void> _openAddCheckup() async {
    final saved = await Navigator.of(context).push<bool>(
      ClinicalPageRoute<bool>(
        builder: (_) => AddCheckupScreen(initialParent: _selectedParent),
      ),
    );
    if (saved == true) {
      _showStatusSnack('Checkup saved for $_selectedParent.');
    }
  }

  Future<void> _openEditCheckup(Checkup checkup) async {
    final saved = await Navigator.of(context).push<bool>(
      ClinicalPageRoute<bool>(
        builder: (_) => AddCheckupScreen(
          initialParent: checkup.parentName,
          existingCheckup: checkup,
        ),
      ),
    );
    if (saved == true) {
      _showStatusSnack('Checkup updated for ${checkup.parentName}.');
    }
  }

  Future<void> _confirmDeleteCheckup(Checkup checkup) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            PatientIdentityPill(parentName: checkup.parentName),
            const SizedBox(height: 10),
            const Text('Delete Checkup?', style: AppTypography.headline),
          ],
        ),
        content: Text(
          'Remove "${checkup.checkupTitle}" for ${checkup.parentName}? Its appointment reminders will be cancelled.',
          style: AppTypography.body,
        ),
        actions: [
          FButton(
            variant: .outline,
            onPress: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FButton(
            variant: .destructive,
            onPress: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await NotificationService.instance.cancelCheckupNotifications(checkup.id);
      await DatabaseService.instance.deleteCheckup(checkup.id);
      _showStatusSnack('Deleted "${checkup.checkupTitle}".');
    }
  }
}

/// Calm, understated icon button supporting both dark Forest-green headers
/// and light canvas surfaces.
class _QuietHeaderIcon extends StatelessWidget {
  const _QuietHeaderIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.darkSurface = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool darkSurface;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: darkSurface
            ? AppColors.forestSurfaceElevated
            : AppColors.surface,
        shape: CircleBorder(
          side: BorderSide(
            color: darkSurface ? AppColors.borderOnDark : AppColors.border,
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              icon,
              size: 18,
              color: darkSurface
                  ? AppColors.textOnDark
                  : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Outlined pill category filters inspired by the Organic Clinical Minimalism
/// reference UI.
class _SegmentedFilterRow extends StatelessWidget {
  const _SegmentedFilterRow({
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final dur = AppMotion.duration(context, AppMotion.fast);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.map((opt) {
          final active = opt == selected;
          return Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs),
            child: Semantics(
              button: true,
              selected: active,
              label: opt,
              child: InkWell(
                onTap: () => onSelect(opt),
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                child: AnimatedContainer(
                  duration: dur,
                  curve: AppMotion.easeStandard,
                  constraints: const BoxConstraints(minHeight: 38),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: active ? AppColors.forestGreen : AppColors.surface,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                    border: Border.all(
                      color: active
                          ? AppColors.forestGreen
                          : AppColors.borderStrong,
                      width: 1,
                    ),
                  ),
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: dur,
                      curve: AppMotion.easeStandard,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                        color: active
                            ? AppColors.textOnDark
                            : AppColors.textPrimary,
                      ),
                      child: Text(opt, maxLines: 1),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// Compact upcoming checkup row with calendar date tile on the Home screen.
class _NextCheckupRow extends StatelessWidget {
  const _NextCheckupRow({
    required this.checkup,
    required this.parentName,
    required this.referenceDate,
    required this.onTap,
  });

  final Checkup? checkup;
  final String parentName;
  final DateTime referenceDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = checkup;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: c == null
                ? Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          FLucideIcons.calendarDays,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          'No checkup scheduled for $parentName',
                          style: AppTypography.bodyMuted,
                        ),
                      ),
                      const Icon(
                        FLucideIcons.plus,
                        size: 16,
                        color: AppColors.forestGreen,
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Container(
                        width: 46,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.infoBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            Text(
                              AppDateUtils.formatDayMonth(c.appointmentDateTime)
                                  .split(' ')
                                  .last
                                  .toUpperCase(),
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                                color: AppColors.info,
                              ),
                            ),
                            Text(
                              '${c.appointmentDateTime.day}',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                height: 1.05,
                                color: AppColors.textPrimary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.checkupTitle,
                              style: AppTypography.subtitle.copyWith(
                                fontSize: 14.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 1),
                            Text(
                              '${c.doctorOrHospital} · ${AppDateUtils.checkupCountdownLabel(c.appointmentDateTime, fromDate: referenceDate)}',
                              style: AppTypography.bodyMuted.copyWith(
                                fontSize: 12.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        FLucideIcons.chevronRight,
                        size: 16,
                        color: AppColors.textDisabled,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Clean flat settings/action row used inside [GroupedListContainer].
class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconColor = AppColors.forestGreen,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 13,
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.subtitle.copyWith(fontSize: 14.5),
                  ),
                  Text(
                    subtitle,
                    style: AppTypography.bodyMuted.copyWith(fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const Icon(
              FLucideIcons.chevronRight,
              size: 16,
              color: AppColors.textDisabled,
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderAlertItem {
  const _ReminderAlertItem({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.scheduledAt,
    required this.isUrgent,
    required this.onTap,
  });

  final String kind;
  final String title;
  final String subtitle;
  final DateTime scheduledAt;
  final bool isUrgent;
  final VoidCallback onTap;
}
