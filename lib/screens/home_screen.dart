import 'package:flutter/foundation.dart';
import 'package:forui/forui.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/components/accessible_empty_state.dart';
import '../design_system/components/app_surface_card.dart';
import '../design_system/components/daily_medication_summary.dart';
import '../design_system/components/dashboard_section_header.dart';
import '../design_system/components/forest_page_header.dart';
import '../design_system/components/parent_profile_switcher.dart';
import '../design_system/components/prescription_document_card.dart';
import '../design_system/components/refill_countdown_card.dart';
import '../design_system/components/reminder_timeline_item.dart';
import '../design_system/components/responsive_bottom_nav.dart';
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
import '../widgets/dashboard_card.dart';
import '../widgets/medicine_card.dart';
import 'add_checkup_screen.dart';
import 'add_medicine_screen.dart';
import 'medicine_details_screen.dart';
import 'prescription_view_screen.dart';

/// Main application shell featuring responsive navigation (floating Forest-green
/// bottom bar on phones/tablets, persistent Forest-green side rail on wide
/// displays) and all 5 redesigned screens.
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
        final useSideRail = constraints.maxWidth >= 960;

        final content = AnimatedBuilder(
          animation: listenable,
          builder: (context, _) {
            switch (_navIndex) {
              case 1:
                return _buildMedicationsTab(db, hasFloatingNav: !useSideRail);
              case 2:
                return _buildCheckupsTab(db, hasFloatingNav: !useSideRail);
              case 3:
                return _buildRemindersTab(db, hasFloatingNav: !useSideRail);
              case 4:
                return _buildProfileTab(db, hasFloatingNav: !useSideRail);
              case 0:
              default:
                return _buildHomeDashboardTab(db, hasFloatingNav: !useSideRail);
            }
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
  // Tab 0: Home Dashboard
  // ---------------------------------------------------------------------------

  String? _nextDoseLabel(List<Medicine> todaysMedicines) {
    if (todaysMedicines.isEmpty) return null;
    final nowMinutes = _now.hour * 60 + _now.minute;
    int? soonestUpcoming;
    int? earliestAny;

    for (final med in todaysMedicines) {
      for (final slot in med.effectiveTimeSlots) {
        final mins = med.minutesForSlot(slot);
        if (earliestAny == null || mins < earliestAny) earliestAny = mins;
        if (mins >= nowMinutes) {
          if (soonestUpcoming == null || mins < soonestUpcoming) {
            soonestUpcoming = mins;
          }
        }
      }
    }

    if (soonestUpcoming != null) {
      return 'Next ${AppDateUtils.formatMinutes(soonestUpcoming)}';
    }
    return earliestAny != null
        ? 'Done · ${AppDateUtils.formatMinutes(earliestAny)}'
        : null;
  }

  Widget _buildHomeDashboardTab(
    DatabaseService db, {
    required bool hasFloatingNav,
  }) {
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
    final slotCounts = db.getSlotTabletCountsForParent(
      _selectedParent,
      date: today,
    );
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
    final nextDose = _nextDoseLabel(todaysMedicines);
    final bottomPad = hasFloatingNav
        ? AppSpacing.floatingNavClearance
        : AppSpacing.xl;

    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: bottomPad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeroHeader(),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!_notificationsEnabled) ...[
                      _buildPermissionBanner(),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    ParentProfileSwitcher(
                      selectedParent: _selectedParent,
                      onChanged: (parent) =>
                          setState(() => _selectedParent = parent),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Summary + Highlights adaptive grid
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide =
                            constraints.maxWidth >= AppSpacing.tabletBreakpoint;

                        final summaryCard = DailyMedicationSummary(
                          todaysMedicineCount: todaysMedicines.length,
                          totalDosesCount: totalDoses,
                          morningCount:
                              slotCounts[AppConstants.slotMorning] ?? 0,
                          eveningCount:
                              slotCounts[AppConstants.slotAfternoon] ?? 0,
                          nightCount: slotCounts[AppConstants.slotNight] ?? 0,
                          nextDoseLabel: nextDose,
                          onTap: () => setState(() => _navIndex = 1),
                        );

                        final checkupCard = DashboardCard(
                          title: 'Next Checkup',
                          value: nextCheckup == null
                              ? 'None scheduled'
                              : nextCheckup.checkupTitle,
                          subtitle: nextCheckup == null
                              ? 'Tap to add doctor appointment'
                              : '${AppDateUtils.formatShortDate(nextCheckup.appointmentDateTime)} · ${AppDateUtils.checkupCountdownLabel(nextCheckup.appointmentDateTime, fromDate: _now)}',
                          icon: FLucideIcons.stethoscope,
                          accentColor: AppColors.info,
                          iconBackground: AppColors.infoBg,
                          onTap: () => setState(() => _navIndex = 2),
                        );

                        final refillCard = RefillCountdownCard(
                          endingSoon: endingSoonMedicines,
                          referenceDate: today,
                          onTapMedicine: _openMedicineDetails,
                          onViewAll: () => setState(() {
                            _reminderFilter = 'Expiry';
                            _navIndex = 3;
                          }),
                        );

                        if (isWide) {
                          return Column(
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(flex: 3, child: summaryCard),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    flex: 2,
                                    child: Column(
                                      children: [
                                        checkupCard,
                                        const SizedBox(height: AppSpacing.sm),
                                        refillCard,
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          );
                        }

                        return Column(
                          children: [
                            summaryCard,
                            const SizedBox(height: AppSpacing.sm),
                            checkupCard,
                            const SizedBox(height: AppSpacing.sm),
                            refillCard,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Shared Parent Prescription Card
                    PrescriptionDocumentCard(
                      parentName: _selectedParent,
                      pagePaths: rxPages,
                      onViewPage: (index) => _openParentPrescriptionViewer(
                        rxPages,
                        initialIndex: index,
                      ),
                      onAddFromGallery: () =>
                          _addPrescriptionPages(source: 'gallery'),
                      onAddFromCamera: () =>
                          _addPrescriptionPages(source: 'camera'),
                      onAddPdf: () => _addPrescriptionPages(source: 'pdf'),
                      onShowAddSheet: _showAddPrescriptionPageSheet,
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Today's Medicines
                    DashboardSectionHeader(
                      title: "Today's Medicines ($_selectedParent)",
                      icon: FLucideIcons.pill,
                      actionLabel: 'View All',
                      onAction: () => setState(() => _navIndex = 1),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (todaysMedicines.isEmpty)
                      AccessibleEmptyState(
                        icon: FLucideIcons.pill,
                        title:
                            "No medicines scheduled today for $_selectedParent",
                        subtitle:
                            'Add Morning, Afternoon/Evening, or Night schedules with automatic refill reminders.',
                        actionLabel: 'Add Medicine',
                        onAction: _openAddMedicine,
                      )
                    else
                      ...todaysMedicines.map((med) {
                        final effectiveRxPages = db
                            .getEffectivePrescriptionPaths(med)
                            .where((p) => ImageService.instance.imageExists(p))
                            .toList();
                        return MedicineCard(
                          medicine: med,
                          referenceDate: _now,
                          onTapDetails: () => _openMedicineDetails(med),
                          onViewPrescription: effectiveRxPages.isEmpty
                              ? null
                              : () => _openPrescriptionPaths(
                                    effectiveRxPages,
                                    "$_selectedParent's Prescription",
                                  ),
                        );
                      }),
                    const SizedBox(height: AppSpacing.lg),

                    // Primary Add Action + Secondary utility actions
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final addButton = SizedBox(
                          height: AppSpacing.buttonHeightLg,
                          child: ElevatedButton.icon(
                            onPressed: _showAddOptionsSheet,
                            icon: const Icon(FLucideIcons.plus, size: 20),
                            label: const Text('Add Medicine / Checkup'),
                          ),
                        );
                        final testButton = SizedBox(
                          height: AppSpacing.buttonHeight,
                          child: OutlinedButton.icon(
                            onPressed: _triggerTestNotification,
                            icon: const Icon(FLucideIcons.bellRing, size: 18),
                            label: const Text('Test Notification'),
                          ),
                        );
                        final dataButton = SizedBox(
                          height: AppSpacing.buttonHeight,
                          child: OutlinedButton.icon(
                            onPressed: _showDataAndPdfSheet,
                            icon: const Icon(FLucideIcons.fileText, size: 18),
                            label: const Text('PDF / Backup Data'),
                          ),
                        );

                        if (constraints.maxWidth >= 680) {
                          return Row(
                            children: [
                              Expanded(flex: 2, child: addButton),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(child: testButton),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(child: dataButton),
                            ],
                          );
                        }

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            addButton,
                            const SizedBox(height: AppSpacing.xs),
                            Row(
                              children: [
                                Expanded(child: testButton),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(child: dataButton),
                              ],
                            ),
                          ],
                        );
                      },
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

  Widget _buildHeroHeader() {
    final topInset = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.forestGreen,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(AppSpacing.radiusHeader),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.maxContentWidth,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              topInset + AppSpacing.md,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: Image.asset(
                        AppConstants.appLogoAsset,
                        width: 38,
                        height: 38,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppConstants.appName,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textOnDark,
                              letterSpacing: -0.2,
                            ),
                          ),
                          Text(
                            'Mom & Dad Health Reminder',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textOnDarkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _HeaderIconButton(
                      icon: FLucideIcons.bellRing,
                      tooltip: 'Send Test Notification',
                      onTap: _triggerTestNotification,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    _HeaderIconButton(
                      icon: FLucideIcons.settings,
                      tooltip: 'Profile & Settings',
                      onTap: () => setState(() => _navIndex = 4),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppDateUtils.greetingForTime(_now),
                            style: const TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textOnDark,
                              height: 1.15,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            "Let's keep Mom and Dad healthy today.",
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.textOnDarkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.forestSurfaceElevated,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusPill,
                        ),
                        border: Border.all(color: AppColors.borderOnDark),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            FLucideIcons.calendar,
                            size: 14,
                            color: AppColors.electricLime,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            AppDateUtils.formatChipDate(_now),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textOnDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 1: Medications
  // ---------------------------------------------------------------------------

  Widget _buildMedicationsTab(
    DatabaseService db, {
    required bool hasFloatingNav,
  }) {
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
          subtitle: '${allMeds.length} medicines for $_selectedParent',
          trailing: ElevatedButton.icon(
            onPressed: _openAddMedicine,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(84, 42),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            icon: const Icon(FLucideIcons.plus, size: 17),
            label: const Text('Add'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxListWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ParentProfileSwitcher(
                    selectedParent: _selectedParent,
                    onChanged: (parent) =>
                        setState(() => _selectedParent = parent),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['All', 'Today', 'Ending Soon'].map((f) {
                        final selected = _medFilter == f;
                        return Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.xs),
                          child: _FilterPillButton(
                            label: f,
                            selected: selected,
                            onTap: () => setState(() => _medFilter = f),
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
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              hasFloatingNav
                  ? AppSpacing.floatingNavClearance
                  : AppSpacing.xl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxListWidth,
                ),
                child: filtered.isEmpty
                    ? AccessibleEmptyState(
                        icon: FLucideIcons.pill,
                        title: 'No matching medicines for $_selectedParent',
                        subtitle:
                            'Add a medicine with Morning, Afternoon/Evening, or Night timings.',
                        actionLabel: 'Add Medicine',
                        onAction: _openAddMedicine,
                      )
                    : Column(
                        children: filtered.map((med) {
                          final effectiveRxPages = db
                              .getEffectivePrescriptionPaths(med)
                              .where((p) => ImageService.instance.imageExists(p))
                              .toList();
                          return MedicineCard(
                            medicine: med,
                            referenceDate: _now,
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
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 2: Doctor Checkups
  // ---------------------------------------------------------------------------

  Widget _buildCheckupsTab(
    DatabaseService db, {
    required bool hasFloatingNav,
  }) {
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
          subtitle: '${upcoming.length} upcoming for $_selectedParent',
          trailing: ElevatedButton.icon(
            onPressed: _openAddCheckup,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(84, 42),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            icon: const Icon(FLucideIcons.plus, size: 17),
            label: const Text('Add'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSpacing.maxListWidth,
              ),
              child: ParentProfileSwitcher(
                selectedParent: _selectedParent,
                onChanged: (parent) => setState(() => _selectedParent = parent),
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              hasFloatingNav
                  ? AppSpacing.floatingNavClearance
                  : AppSpacing.xl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxListWidth,
                ),
                child: allCheckups.isEmpty
                    ? AccessibleEmptyState(
                        icon: FLucideIcons.calendarDays,
                        title: 'No doctor checkups for $_selectedParent',
                        subtitle:
                            'Add an appointment to receive reminders 3 days before, 1 day before, and on the day.',
                        actionLabel: 'Add Checkup',
                        onAction: _openAddCheckup,
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (upcoming.isNotEmpty) ...[
                            const DashboardSectionHeader(
                              title: 'Upcoming Appointments',
                              icon: FLucideIcons.calendarClock,
                            ),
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
                            const DashboardSectionHeader(
                              title: 'Past Appointments',
                              icon: FLucideIcons.clock,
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
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 3: Reminders
  // ---------------------------------------------------------------------------

  Widget _buildRemindersTab(
    DatabaseService db, {
    required bool hasFloatingNav,
  }) {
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
          trailing: ElevatedButton.icon(
            onPressed: _triggerTestNotification,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(84, 42),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            icon: const Icon(FLucideIcons.bellRing, size: 16),
            label: const Text('Test'),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              hasFloatingNav
                  ? AppSpacing.floatingNavClearance
                  : AppSpacing.xl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxListWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ['All', 'Medicine', 'Expiry', 'Checkup'].map(
                          (filter) {
                            final selected = _reminderFilter == filter;
                            return Padding(
                              padding: const EdgeInsets.only(
                                right: AppSpacing.xs,
                              ),
                              child: _FilterPillButton(
                                label: filter,
                                selected: selected,
                                onTap: () =>
                                    setState(() => _reminderFilter = filter),
                              ),
                            );
                          },
                        ).toList(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const DashboardSectionHeader(
                      title: 'Upcoming Alerts',
                      icon: FLucideIcons.bell,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (alerts.isEmpty)
                      const AccessibleEmptyState(
                        icon: FLucideIcons.bellOff,
                        title: 'No upcoming alerts',
                        subtitle:
                            'Add medicines or doctor checkups, or tap "Test" above to verify notifications.',
                      )
                    else ...[
                      if (todayAlerts.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Text(
                            'Today',
                            style: AppTypography.label.copyWith(
                              color: AppColors.forestGreen,
                            ),
                          ),
                        ),
                        ...todayAlerts.map(
                          (alert) => ReminderTimelineItem(
                            kind: alert.kind,
                            title: alert.title,
                            subtitle: alert.subtitle,
                            dateLabel: 'Today',
                            isUrgent: alert.isUrgent,
                            isToday: true,
                            onTap: alert.onTap,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      if (upcomingAlerts.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: const Text(
                            'Later',
                            style: AppTypography.label,
                          ),
                        ),
                        ...upcomingAlerts.map(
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
  // Tab 4: Profile & Settings
  // ---------------------------------------------------------------------------

  Widget _buildProfileTab(
    DatabaseService db, {
    required bool hasFloatingNav,
  }) {
    final today = AppDateUtils.dateOnly(_now);
    return Column(
      children: [
        const ForestPageHeader(
          title: 'Profiles & Settings',
          subtitle: 'Notifications, backups & health reports',
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              hasFloatingNav
                  ? AppSpacing.floatingNavClearance
                  : AppSpacing.xl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSpacing.maxListWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ...AppConstants.parents.map((parent) {
                      final totalMeds = db.getMedicinesForParent(parent).length;
                      final todaysMeds = db
                          .getScheduledMedicinesForParent(parent, date: today)
                          .length;
                      final totalDoses = db.getTotalDosesCount(
                        parent,
                        date: today,
                      );
                      final checkups = db
                          .getUpcomingCheckupsForParent(parent, from: _now)
                          .length;
                      final hasRx =
                          db.getParentPrescriptionPath(parent) != null;
                      final avatarAsset = parent == AppConstants.parentMom
                          ? AppConstants.momAvatarAsset
                          : AppConstants.dadAvatarAsset;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: AppSurfaceCard(
                          child: Row(
                            children: [
                              Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.electricLime,
                                    width: 2,
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 26,
                                  backgroundColor: AppColors.surfaceMuted,
                                  backgroundImage: AssetImage(avatarAsset),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      parent,
                                      style: AppTypography.title,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '$totalMeds medicines · $todaysMeds today ($totalDoses doses)',
                                      style: AppTypography.bodyMuted,
                                    ),
                                    Text(
                                      '$checkups upcoming checkups · ${hasRx ? 'Prescription saved' : 'No prescription yet'}',
                                      style: AppTypography.bodyMuted.copyWith(
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              FButton(
                                variant: .outline,
                                size: .sm,
                                onPress: () => setState(() {
                                  _selectedParent = parent;
                                  _navIndex = 0;
                                }),
                                child: const Text('View'),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: AppSpacing.xs),
                    AppSurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: _notificationsEnabled
                                      ? AppColors.successBg
                                      : AppColors.warningBg,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                                child: Icon(
                                  _notificationsEnabled
                                      ? FLucideIcons.bellRing
                                      : FLucideIcons.bellOff,
                                  size: 18,
                                  color: _notificationsEnabled
                                      ? AppColors.success
                                      : AppColors.warning,
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Notification Settings',
                                      style: AppTypography.subtitle,
                                    ),
                                    Text(
                                      _notificationsEnabled
                                          ? 'Reminders enabled'
                                          : 'Permission needed',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: _notificationsEnabled
                                            ? AppColors.success
                                            : AppColors.warning,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          const Text(
                            'Offline alerts for Morning/Afternoon/Night doses, 6-day refill countdowns, and doctor checkups.',
                            style: AppTypography.bodyMuted,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              FButton(
                                onPress: _triggerTestNotification,
                                prefix: const Icon(
                                  FLucideIcons.bellRing,
                                  size: 16,
                                ),
                                child: const Text('Test Notification'),
                              ),
                              FButton(
                                variant: .outline,
                                onPress: () async {
                                  await NotificationService.instance
                                      .requestPermissions(
                                        requestExactAlarms: true,
                                      );
                                  await _rescheduleOnResume();
                                },
                                prefix: const Icon(
                                  FLucideIcons.shieldCheck,
                                  size: 16,
                                ),
                                child: const Text('Allow Permissions'),
                              ),
                              FButton(
                                variant: .outline,
                                onPress: () async {
                                  await _rescheduleOnResume();
                                  _showStatusSnack(
                                    'All active reminders refreshed.',
                                  );
                                },
                                prefix: const Icon(
                                  FLucideIcons.refreshCw,
                                  size: 16,
                                ),
                                child: const Text('Refresh Reminders'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _buildDataAndPdfCard(),
                    const SizedBox(height: AppSpacing.sm),
                    const AppSurfaceCard(
                      child: Row(
                        children: [
                          Icon(
                            FLucideIcons.info,
                            size: 20,
                            color: AppColors.forestGreen,
                          ),
                          SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tablet Alert · Privacy & Offline Mode',
                                  style: AppTypography.subtitle,
                                ),
                                SizedBox(height: 2),
                                Text(
                                  '100% offline. All medicines, checkups, and prescriptions stay securely on this device with no cloud accounts or tracking.',
                                  style: AppTypography.bodyMuted,
                                ),
                              ],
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

  Widget _buildDataAndPdfCard() {
    return AppSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                FLucideIcons.fileText,
                size: 20,
                color: AppColors.forestGreen,
              ),
              SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'PDF Reports & Backup',
                  style: AppTypography.subtitle,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          const Text(
            'Export Mom & Dad\'s medicines, checkups, and prescriptions as a PDF report or offline JSON backup.',
            style: AppTypography.bodyMuted,
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              FButton(
                onPress: _sharePdfWithScopePrompt,
                prefix: const Icon(FLucideIcons.share2, size: 16),
                child: const Text('Share PDF Report'),
              ),
              FButton(
                variant: .outline,
                onPress: _downloadPdfWithScopePrompt,
                prefix: const Icon(FLucideIcons.fileText, size: 16),
                child: const Text('Download PDF'),
              ),
              FButton(
                variant: .outline,
                onPress: _downloadBackupData,
                prefix: const Icon(FLucideIcons.download, size: 16),
                child: const Text('Download Backup'),
              ),
              FButton(
                variant: .outline,
                onPress: _shareBackupData,
                prefix: const Icon(FLucideIcons.share2, size: 16),
                child: const Text('Share Backup'),
              ),
              FButton(
                variant: .outline,
                onPress: _restoreBackupData,
                prefix: const Icon(FLucideIcons.upload, size: 16),
                child: const Text('Restore Backup (JSON / PDF)'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionBanner() {
    return AppSurfaceCard(
      backgroundColor: AppColors.warningBg,
      borderColor: AppColors.warning.withValues(alpha: 0.45),
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          const Icon(
            FLucideIcons.bellOff,
            size: 20,
            color: AppColors.warning,
          ),
          const SizedBox(width: AppSpacing.sm),
          const Expanded(
            child: Text(
              'Enable notification permission so reminders alert on time.',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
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

  Future<List<String>> _addPrescriptionPages({
    required String source,
  }) async {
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
              _SheetOptionTile(
                icon: FLucideIcons.image,
                title: 'Choose from Gallery',
                subtitle: 'Select one or more prescription photos',
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              const SizedBox(height: AppSpacing.xs),
              _SheetOptionTile(
                icon: FLucideIcons.camera,
                title: 'Take Photo with Camera',
                subtitle: 'Capture a crisp prescription page',
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              const SizedBox(height: AppSpacing.xs),
              _SheetOptionTile(
                icon: FLucideIcons.fileUp,
                title: 'Insert PDF Prescription',
                subtitle: 'Attach an existing PDF document or report',
                isAccentError: true,
                onTap: () => Navigator.pop(ctx, 'pdf'),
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

  void _showAddPrescriptionPageSheet() {
    _promptAddPrescriptionPage();
  }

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
              _SheetOptionTile(
                icon: FLucideIcons.image,
                title: 'Choose from Gallery',
                subtitle: 'Pick a replacement photo',
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              const SizedBox(height: AppSpacing.xs),
              _SheetOptionTile(
                icon: FLucideIcons.camera,
                title: 'Take Photo with Camera',
                subtitle: 'Capture a new page photo',
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              const SizedBox(height: AppSpacing.xs),
              _SheetOptionTile(
                icon: FLucideIcons.fileUp,
                title: 'Insert PDF Prescription',
                subtitle: 'Replace with a PDF document',
                isAccentError: true,
                onTap: () => Navigator.pop(ctx, 'pdf'),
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
              const Text(
                'Download & Share Data',
                style: AppTypography.headline,
              ),
              const SizedBox(height: AppSpacing.md),
              _SheetOptionTile(
                icon: FLucideIcons.share2,
                title: 'Share Health Report (PDF)',
                subtitle: 'Send tablets, checkups & prescriptions via WhatsApp or Email',
                onTap: () {
                  Navigator.pop(ctx);
                  _sharePdfWithScopePrompt();
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              _SheetOptionTile(
                icon: FLucideIcons.fileText,
                title: 'Download Health Report (PDF)',
                subtitle: 'Save a printable PDF report locally',
                onTap: () {
                  Navigator.pop(ctx);
                  _downloadPdfWithScopePrompt();
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              _SheetOptionTile(
                icon: FLucideIcons.download,
                title: 'Download Offline Backup (.json)',
                subtitle: 'Save all medicines, checkups & prescriptions',
                onTap: () {
                  Navigator.pop(ctx);
                  _downloadBackupData();
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              _SheetOptionTile(
                icon: FLucideIcons.upload,
                title: 'Restore from Backup (.json / .pdf)',
                subtitle: 'Import tablets, checkups & prescriptions automatically',
                onTap: () {
                  Navigator.pop(ctx);
                  _restoreBackupData();
                },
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

  Future<void> _shareBackupData() async {
    try {
      await DataTransferService.instance.shareBackup();
    } catch (e) {
      _showStatusSnack('Could not share backup: $e', isError: true);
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
        content: Text(message, style: const TextStyle(fontSize: 14.5)),
        backgroundColor: isError ? AppColors.error : AppColors.success,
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
      MaterialPageRoute<void>(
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
      MaterialPageRoute<void>(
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
              _SheetOptionTile(
                icon: FLucideIcons.pill,
                title: 'Add Medicine',
                subtitle:
                    'Morning, Afternoon/Evening, or Night timings with 6-day refill alerts',
                onTap: () {
                  Navigator.pop(ctx);
                  _openAddMedicine();
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              _SheetOptionTile(
                icon: FLucideIcons.hospital,
                title: 'Add Doctor Checkup',
                subtitle: '3-day, 1-day & appointment-day reminders',
                onTap: () {
                  Navigator.pop(ctx);
                  _openAddCheckup();
                },
              ),
              const SizedBox(height: AppSpacing.xs),
              _SheetOptionTile(
                icon: FLucideIcons.fileUp,
                title: 'Import PDF / Backup Data',
                subtitle:
                    'Restore tablets, checkups & prescriptions from a backup file',
                onTap: () {
                  Navigator.pop(ctx);
                  _restoreBackupData();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openAddMedicine() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddMedicineScreen(initialParent: _selectedParent),
      ),
    );
  }

  void _openMedicineDetails(Medicine medicine) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MedicineDetailsScreen(medicineId: medicine.id),
      ),
    );
  }

  void _openAddCheckup() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddCheckupScreen(initialParent: _selectedParent),
      ),
    );
  }

  void _openEditCheckup(Checkup checkup) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddCheckupScreen(
          initialParent: checkup.parentName,
          existingCheckup: checkup,
        ),
      ),
    );
  }

  Future<void> _confirmDeleteCheckup(Checkup checkup) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Checkup?', style: AppTypography.headline),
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
    }
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.forestSurfaceElevated,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 19, color: AppColors.textOnDark),
          ),
        ),
      ),
    );
  }
}

class _FilterPillButton extends StatelessWidget {
  const _FilterPillButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.forestGreen : AppColors.surface,
            borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
            border: Border.all(
              color: selected ? AppColors.forestGreen : AppColors.border,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: selected
                    ? AppColors.textOnDark
                    : AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetOptionTile extends StatelessWidget {
  const _SheetOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isAccentError = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isAccentError;

  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.sm),
      backgroundColor: AppColors.background,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isAccentError ? AppColors.errorBg : AppColors.limeTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              icon,
              size: 20,
              color: isAccentError ? AppColors.error : AppColors.forestGreen,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTypography.subtitle),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.bodyMuted.copyWith(fontSize: 12.5),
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
