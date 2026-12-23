import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../models/checkup.dart';
import '../models/medicine.dart';
import '../services/data_transfer_service.dart';
import '../services/database_service.dart';
import '../services/image_service.dart';
import '../services/notification_service.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';
import '../widgets/checkup_card.dart';
import '../widgets/dashboard_card.dart';
import '../widgets/medicine_card.dart';
import '../widgets/rx_image.dart';
import 'add_checkup_screen.dart';
import 'add_medicine_screen.dart';
import 'medicine_details_screen.dart';
import 'prescription_view_screen.dart';

/// Main application shell featuring the primary Home dashboard (with separate
/// Mom & Dad tabs, shared per-person prescription upload, Test Notification,
/// and responsive cards) alongside Medications, Checkups, Reminders, and Profile.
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

    return Scaffold(
      backgroundColor: AppConstants.softLavender,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: listenable,
          builder: (context, _) {
            switch (_navIndex) {
              case 1:
                return _buildMedicationsTab(db);
              case 2:
                return _buildCheckupsTab(db);
              case 3:
                return _buildRemindersTab(db);
              case 4:
                return _buildProfileTab(db);
              case 0:
              default:
                return _buildHomeDashboardTab(db);
            }
          },
        ),
      ),
      bottomNavigationBar: _buildBottomNavBar(),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 0: Main Dashboard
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

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1220),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildPurpleHeroHeader(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!_notificationsEnabled) ...[
                      _buildPermissionBanner(),
                      const SizedBox(height: 14),
                    ],
                    _buildParentSegmentedTabs(db, today),
                    const SizedBox(height: 16),
                    _buildDashboardSummaryRow(
                      todaysMedCount: todaysMedicines.length,
                      totalDoses: totalDoses,
                      slotCounts: slotCounts,
                      nextCheckup: nextCheckup,
                    ),
                    const SizedBox(height: 18),

                    // Dedicated One-Prescription-Per-Person Section
                    _buildParentPrescriptionCard(db),
                    const SizedBox(height: 18),

                    // Today's Medicines header + View All
                    Row(
                      children: [
                        const Icon(
                          Icons.medication_rounded,
                          color: AppConstants.primaryPurple,
                          size: 24,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            "Today's Medicines ($_selectedParent)",
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: AppConstants.textDark,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => setState(() => _navIndex = 1),
                          iconAlignment: IconAlignment.end,
                          icon: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 18,
                          ),
                          label: const Text(
                            'View All',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (todaysMedicines.isEmpty)
                      _EmptyStateCard(
                        icon: Icons.medication_outlined,
                        title:
                            "No medicines scheduled today for $_selectedParent",
                        subtitle:
                            'Tap "Add Medicine / Checkup" below to add Morning, Afternoon, or Night schedules.',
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
                    const SizedBox(height: 16),

                    _buildHighlightsRow(
                      endingSoon: endingSoonMedicines,
                      nextCheckup: nextCheckup,
                      today: today,
                    ),
                    const SizedBox(height: 18),

                    // Primary Add Button + Test Notification + Share / Download Data
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final addButton = SizedBox(
                          height: 58,
                          child: ElevatedButton.icon(
                            onPressed: _showAddOptionsSheet,
                            icon: const Icon(Icons.add_rounded, size: 26),
                            label: const Text(
                              'Add Medicine / Checkup',
                              style: TextStyle(
                                fontSize: 17.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        );
                        final testButton = SizedBox(
                          height: 54,
                          child: OutlinedButton.icon(
                            onPressed: _triggerTestNotification,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: AppConstants.white,
                            ),
                            icon: const Icon(
                              Icons.notifications_active_outlined,
                              size: 22,
                            ),
                            label: const Text(
                              'Test Notification',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );
                        final dataButton = SizedBox(
                          height: 54,
                          child: OutlinedButton.icon(
                            onPressed: _showDataAndPdfSheet,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: AppConstants.white,
                            ),
                            icon: const Icon(
                              Icons.picture_as_pdf_outlined,
                              size: 22,
                            ),
                            label: const Text(
                              'PDF / Backup Data',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        );

                        if (constraints.maxWidth >= 720) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              addButton,
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(child: testButton),
                                  const SizedBox(width: 12),
                                  Expanded(child: dataButton),
                                ],
                              ),
                            ],
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            addButton,
                            const SizedBox(height: 10),
                            testButton,
                            const SizedBox(height: 10),
                            dataButton,
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildParentPrescriptionCard(DatabaseService db) {
    final rxPages = db
        .getParentPrescriptionPaths(_selectedParent)
        .where((p) => ImageService.instance.imageExists(p))
        .toList();
    final hasRx = rxPages.isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppConstants.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppConstants.lavenderBorder, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppConstants.primaryPurple.withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppConstants.lightPurple,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: AppConstants.primaryPurple,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "$_selectedParent's Prescription",
                      style: const TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                        color: AppConstants.textDark,
                      ),
                    ),
                    Text(
                      hasRx
                          ? '${rxPages.length} ${rxPages.length == 1 ? 'page' : 'pages'} saved • Shared across all of $_selectedParent\'s tablets'
                          : 'Upload 1 or more pages once — shared for all $_selectedParent tablets',
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: AppConstants.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (hasRx) ...[
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: rxPages.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final itemPath = rxPages[index];
                  final isPdf = ImageService.isPdfPath(itemPath);
                  return GestureDetector(
                    onTap: () => _openParentPrescriptionViewer(
                      rxPages,
                      initialIndex: index,
                    ),
                    child: Stack(
                      children: [
                        if (isPdf)
                          Container(
                            width: 82,
                            height: 96,
                            decoration: BoxDecoration(
                              color: AppConstants.urgentRedBg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: AppConstants.urgentRed.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.picture_as_pdf_rounded,
                                  size: 34,
                                  color: AppConstants.urgentRed,
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'PDF',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: AppConstants.urgentRed,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: RxImage(
                              path: itemPath,
                              width: 82,
                              height: 96,
                              fit: BoxFit.cover,
                            ),
                          ),
                        Positioned(
                          left: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isPdf ? 'PDF ${index + 1}' : 'Page ${index + 1}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ElevatedButton.icon(
                  onPressed: () => _openParentPrescriptionViewer(rxPages),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(110, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: const Icon(Icons.visibility_outlined, size: 20),
                  label: Text(
                    rxPages.length > 1 ? 'View All (${rxPages.length})' : 'View',
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _showAddPrescriptionPageSheet,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(120, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: const Icon(Icons.add_a_photo_outlined, size: 20),
                  label: const Text(
                    'Add Page / PDF',
                    style: TextStyle(fontSize: 15),
                  ),
                ),
              ],
            ),
          ] else
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _addPrescriptionPages(source: 'gallery'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(110, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.photo_library_outlined, size: 20),
                  label: const Text(
                    'Gallery',
                    style: TextStyle(fontSize: 15),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _addPrescriptionPages(source: 'camera'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(110, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.camera_alt_outlined, size: 20),
                  label: const Text(
                    'Camera',
                    style: TextStyle(fontSize: 15),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => _addPrescriptionPages(source: 'pdf'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(120, 48),
                    foregroundColor: AppConstants.urgentRed,
                    side: BorderSide(
                      color: AppConstants.urgentRed.withValues(alpha: 0.45),
                      width: 1.4,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                  label: const Text(
                    'Insert PDF',
                    style: TextStyle(fontSize: 15),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildPurpleHeroHeader() {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppConstants.deepPurple,
              AppConstants.primaryPurple,
              AppConstants.vividPurple,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -30,
              top: -30,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          AppConstants.appLogoAsset,
                          width: 42,
                          height: 42,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          AppConstants.appName,
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: AppConstants.white,
                          ),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          tooltip: 'Send Test Notification',
                          icon: const Icon(
                            Icons.notifications_active_outlined,
                            color: AppConstants.white,
                            size: 24,
                          ),
                          onPressed: _triggerTestNotification,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconButton(
                          tooltip: 'Profile & Settings',
                          icon: const Icon(
                            Icons.settings_outlined,
                            color: AppConstants.white,
                            size: 24,
                          ),
                          onPressed: () => setState(() => _navIndex = 4),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final showIllustration = constraints.maxWidth >= 500;
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${AppDateUtils.greetingForTime(_now)} 👋',
                                    style: const TextStyle(
                                      fontSize: 27,
                                      fontWeight: FontWeight.w800,
                                      color: AppConstants.white,
                                      height: 1.15,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    "Let's keep Mom and Dad healthy.",
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      color: Color(0xFFEBD9F7),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 13,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppConstants.white,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.calendar_month_rounded,
                                          size: 18,
                                          color: AppConstants.primaryPurple,
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          AppDateUtils.formatChipDate(_now),
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppConstants.textDark,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (showIllustration) ...[
                            const SizedBox(width: 12),
                            Image.asset(
                              AppConstants.parentsHeaderAsset,
                              height: 160,
                              fit: BoxFit.contain,
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildParentSegmentedTabs(DatabaseService db, DateTime today) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppConstants.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: AppConstants.lavenderBorder, width: 1.3),
        boxShadow: [
          BoxShadow(
            color: AppConstants.primaryPurple.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: AppConstants.parents.map((parent) {
          final isSelected = _selectedParent == parent;
          final avatarAsset = parent == AppConstants.parentMom
              ? AppConstants.momAvatarAsset
              : AppConstants.dadAvatarAsset;

          return Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedParent = parent),
              borderRadius: BorderRadius.circular(28),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  vertical: 10,
                  horizontal: 10,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppConstants.primaryPurple
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: AppConstants.lightPurple,
                        backgroundImage: AssetImage(avatarAsset),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        parent,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: isSelected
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
    );
  }

  Widget _buildDashboardSummaryRow({
    required int todaysMedCount,
    required int totalDoses,
    required Map<String, int> slotCounts,
    required Checkup? nextCheckup,
  }) {
    final medsCard = DashboardCard(
      title: "Today's Medicines",
      value: '$todaysMedCount ${todaysMedCount == 1 ? 'Tablet' : 'Tablets'}',
      subtitle: '$totalDoses total doses today',
      icon: Icons.medication_rounded,
      accentColor: AppConstants.primaryPurple,
      backgroundTint: AppConstants.lightPurple,
      onTap: () => setState(() => _navIndex = 1),
    );

    final slotBreakdownCard = _SlotBreakdownCard(
      morningCount: slotCounts[AppConstants.slotMorning] ?? 0,
      eveningCount: slotCounts[AppConstants.slotAfternoon] ?? 0,
      nightCount: slotCounts[AppConstants.slotNight] ?? 0,
      onTap: () => setState(() => _navIndex = 1),
    );

    final checkupCard = DashboardCard(
      title: 'Next Checkup',
      value: nextCheckup == null
          ? 'None'
          : AppDateUtils.formatShortDate(nextCheckup.appointmentDateTime),
      subtitle: nextCheckup == null
          ? 'No checkups scheduled'
          : '${nextCheckup.checkupTitle} (${AppDateUtils.checkupCountdownLabel(nextCheckup.appointmentDateTime, fromDate: _now)})',
      icon: Icons.event_note_rounded,
      accentColor: AppConstants.checkupBlueAccent,
      backgroundTint: AppConstants.checkupBlueTint,
      onTap: () => setState(() => _navIndex = 2),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 780) {
          return Row(
            children: [
              Expanded(child: medsCard),
              const SizedBox(width: 14),
              Expanded(child: slotBreakdownCard),
              const SizedBox(width: 14),
              Expanded(child: checkupCard),
            ],
          );
        }
        return Column(
          children: [
            medsCard,
            const SizedBox(height: 10),
            slotBreakdownCard,
            const SizedBox(height: 10),
            checkupCard,
          ],
        );
      },
    );
  }

  Widget _buildHighlightsRow({
    required List<Medicine> endingSoon,
    required Checkup? nextCheckup,
    required DateTime today,
  }) {
    final soonest = endingSoon.isNotEmpty ? endingSoon.first : null;

    final endingSoonBox = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppConstants.urgentBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppConstants.urgentOrange.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                color: AppConstants.urgentOrange,
                size: 24,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Medicine Ending Soon',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppConstants.textDark,
                  ),
                ),
              ),
              if (endingSoon.length > 1)
                TextButton(
                  onPressed: () => setState(() {
                    _reminderFilter = 'Expiry';
                    _navIndex = 3;
                  }),
                  child: Text('+${endingSoon.length - 1} more'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: soonest != null
                ? () => _openMedicineDetails(soonest)
                : () => setState(() => _navIndex = 3),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppConstants.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppConstants.urgentRedBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.medication_rounded,
                      color: AppConstants.urgentRed,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: soonest == null
                        ? const Text(
                            'No medicines ending in the next 6 days.',
                            style: TextStyle(
                              fontSize: 14.5,
                              color: AppConstants.textMuted,
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${soonest.medicineName} (${soonest.parentName})',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppConstants.textDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppDateUtils.remainingDaysLabel(
                                  soonest.endDate,
                                  fromDate: today,
                                ),
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppConstants.urgentRed,
                                ),
                              ),
                            ],
                          ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppConstants.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final upcomingCheckupBox = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppConstants.lightPurple,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppConstants.lavenderBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.medical_services_rounded,
                color: AppConstants.primaryPurple,
                size: 24,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Upcoming Checkup',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppConstants.textDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: nextCheckup != null
                ? () => _openEditCheckup(nextCheckup)
                : _openAddCheckup,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppConstants.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppConstants.lightPurple,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.local_hospital_rounded,
                      color: AppConstants.primaryPurple,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: nextCheckup == null
                        ? Text(
                            'No checkups scheduled for $_selectedParent. Tap to add one.',
                            style: const TextStyle(
                              fontSize: 14.5,
                              color: AppConstants.textMuted,
                            ),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                nextCheckup.checkupTitle,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppConstants.textDark,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${nextCheckup.doctorOrHospital} • '
                                '${AppDateUtils.formatShortDate(nextCheckup.appointmentDateTime)} '
                                '(${AppDateUtils.checkupCountdownLabel(nextCheckup.appointmentDateTime, fromDate: _now)})',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: AppConstants.textMuted,
                                ),
                              ),
                            ],
                          ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppConstants.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 760) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: endingSoonBox),
              const SizedBox(width: 16),
              Expanded(child: upcomingCheckupBox),
            ],
          );
        }
        return Column(
          children: [
            endingSoonBox,
            const SizedBox(height: 14),
            upcomingCheckupBox,
          ],
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 1: Medications (with pinned header + clean mobile padding)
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
        _SimplePurpleBar(
          title: 'Medications',
          trailing: ElevatedButton.icon(
            onPressed: _openAddMedicine,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.white,
              foregroundColor: AppConstants.primaryPurple,
              minimumSize: const Size(100, 42),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            icon: const Icon(Icons.add, size: 20),
            label: const Text('Add', style: TextStyle(fontSize: 15)),
          ),
        ),
        // Fixed non-scrolling controls bar so parent tabs never clip under top bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildParentSegmentedTabs(db, today),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: ['All', 'Today', 'Ending Soon'].map((f) {
                        final selected = _medFilter == f;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(
                              f,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: selected
                                    ? AppConstants.white
                                    : AppConstants.textDark,
                              ),
                            ),
                            selected: selected,
                            selectedColor: AppConstants.primaryPurple,
                            backgroundColor: AppConstants.white,
                            showCheckmark: false,
                            onSelected: (_) => setState(() => _medFilter = f),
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
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: filtered.isEmpty
                    ? _EmptyStateCard(
                        icon: Icons.medication_outlined,
                        title: 'No matching medicines for $_selectedParent',
                        subtitle:
                            'Tap "+ Add" above to add a new tablet with Morning, Afternoon, or Night timings.',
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
  // Tab 2: Checkups
  // ---------------------------------------------------------------------------

  Widget _buildCheckupsTab(DatabaseService db) {
    final today = AppDateUtils.dateOnly(_now);
    final checkups = db.getCheckupsForParent(_selectedParent);

    return Column(
      children: [
        _SimplePurpleBar(
          title: 'Doctor Checkups',
          trailing: ElevatedButton.icon(
            onPressed: _openAddCheckup,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.white,
              foregroundColor: AppConstants.primaryPurple,
              minimumSize: const Size(100, 42),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            icon: const Icon(Icons.add, size: 20),
            label: const Text('Add', style: TextStyle(fontSize: 15)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: _buildParentSegmentedTabs(db, today),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: checkups.isEmpty
                    ? _EmptyStateCard(
                        icon: Icons.event_available_outlined,
                        title: 'No doctor checkups for $_selectedParent',
                        subtitle:
                            'Add an appointment to receive automatic reminders 3 days before, 1 day before, and on the appointment day.',
                      )
                    : Column(
                        children: checkups
                            .map(
                              (c) => CheckupCard(
                                checkup: c,
                                referenceDate: _now,
                                onEdit: () => _openEditCheckup(c),
                                onDelete: () => _confirmDeleteCheckup(c),
                              ),
                            )
                            .toList(),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 3: Reminders (includes Test Notification button)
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
                  '${spec.title.split(' ').first} • ${med.dosage} at ${AppDateUtils.formatTime(spec.scheduledAt.hour, spec.scheduledAt.minute)}',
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
                  '${checkup.doctorOrHospital} • ${AppDateUtils.formatDateTime(checkup.appointmentDateTime)}',
              scheduledAt: spec.scheduledAt,
              isUrgent: false,
              onTap: () => _openEditCheckup(checkup),
            ),
          );
        }
      }
    }

    alerts.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));

    return Column(
      children: [
        _SimplePurpleBar(
          title: 'Medicine Reminders',
          trailing: ElevatedButton.icon(
            onPressed: _triggerTestNotification,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.white,
              foregroundColor: AppConstants.primaryPurple,
              minimumSize: const Size(110, 42),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            icon: const Icon(Icons.notifications_active_outlined, size: 19),
            label: const Text('Test', style: TextStyle(fontSize: 15)),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppConstants.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppConstants.lavenderBorder),
                      ),
                      child: Row(
                        children: ['All', 'Medicine', 'Expiry', 'Checkup'].map((
                          filter,
                        ) {
                          final selected = _reminderFilter == filter;
                          return Expanded(
                            child: InkWell(
                              onTap: () =>
                                  setState(() => _reminderFilter = filter),
                              borderRadius: BorderRadius.circular(20),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? AppConstants.primaryPurple
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  filter,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? AppConstants.white
                                        : AppConstants.textDark,
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Upcoming Alerts',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: AppConstants.textDark,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (alerts.isEmpty)
                      const _EmptyStateCard(
                        icon: Icons.notifications_none_rounded,
                        title: 'No upcoming alerts',
                        subtitle:
                            'Add medicines or doctor checkups, or tap "Test" above to verify notifications.',
                      )
                    else
                      ...alerts.map((alert) {
                        final isToday = AppDateUtils.isSameDay(
                          alert.scheduledAt,
                          _now,
                        );
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: alert.isUrgent && isToday
                                ? AppConstants.urgentRedBg
                                : AppConstants.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: alert.isUrgent && isToday
                                  ? AppConstants.urgentRed.withValues(
                                      alpha: 0.35,
                                    )
                                  : AppConstants.lavenderBorder,
                            ),
                          ),
                          child: ListTile(
                            onTap: alert.onTap,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            leading: Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: alert.isUrgent
                                    ? AppConstants.urgentRedBg
                                    : AppConstants.lightPurple,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(
                                alert.kind == 'Checkup'
                                    ? Icons.local_hospital_rounded
                                    : Icons.medication_rounded,
                                color: alert.isUrgent
                                    ? AppConstants.urgentRed
                                    : AppConstants.primaryPurple,
                              ),
                            ),
                            title: Text(
                              alert.title,
                              style: const TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: AppConstants.textDark,
                              ),
                            ),
                            subtitle: Text(
                              alert.subtitle,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: alert.isUrgent
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: alert.isUrgent
                                    ? AppConstants.urgentRed
                                    : AppConstants.textMuted,
                              ),
                            ),
                            trailing: Text(
                              AppDateUtils.relativeReminderDate(
                                alert.scheduledAt,
                                fromDate: _now,
                              ),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppConstants.textMuted,
                              ),
                            ),
                          ),
                        );
                      }),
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
  // Tab 4: Profile & Settings (with Test Notification + Permissions)
  // ---------------------------------------------------------------------------

  Widget _buildProfileTab(DatabaseService db) {
    final today = AppDateUtils.dateOnly(_now);
    return Column(
      children: [
        const _SimplePurpleBar(title: 'Profiles & Notification Settings'),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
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

                      return Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: AppConstants.white,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: AppConstants.lavenderBorder,
                          ),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 32,
                              backgroundColor: AppConstants.lightPurple,
                              backgroundImage: AssetImage(avatarAsset),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    parent,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      color: AppConstants.textDark,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '$totalMeds medicines • $todaysMeds tablets today ($totalDoses doses)\n'
                                    '$checkups upcoming checkups • ${hasRx ? 'Prescription saved' : 'No prescription yet'}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: AppConstants.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () => setState(() {
                                _selectedParent = parent;
                                _navIndex = 0;
                              }),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(76, 44),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                              ),
                              child: const Text('View'),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppConstants.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppConstants.lavenderBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Offline Notification Status',
                            style: TextStyle(
                              fontSize: 18.5,
                              fontWeight: FontWeight.w800,
                              color: AppConstants.textDark,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _notificationsEnabled
                                ? 'Notifications are enabled for Morning/Afternoon/Night doses, 6-day medicine end-date alerts, and checkups.'
                                : 'Notifications are currently disabled. Enable permission to receive alerts.',
                            style: const TextStyle(
                              fontSize: 14.5,
                              color: AppConstants.textMuted,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              ElevatedButton.icon(
                                onPressed: _triggerTestNotification,
                                icon: const Icon(
                                  Icons.notifications_active_outlined,
                                ),
                                label: const Text('Test Notification'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  await NotificationService.instance
                                      .requestPermissions(
                                        requestExactAlarms: true,
                                      );
                                  await _rescheduleOnResume();
                                },
                                icon: const Icon(Icons.security_rounded),
                                label: const Text('Allow Permissions'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () async {
                                  await _rescheduleOnResume();
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'All active reminders refreshed.',
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Refresh Reminders'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildDataAndPdfCard(),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppConstants.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppConstants.lavenderBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Data Download & PDF Sharing',
            style: TextStyle(
              fontSize: 18.5,
              fontWeight: FontWeight.w800,
              color: AppConstants.textDark,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Download Mom & Dad\'s medicines, checkups, and prescriptions as a PDF report or offline backup file, or share directly with doctors/family.',
            style: TextStyle(
              fontSize: 14,
              color: AppConstants.textMuted,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: _sharePdfWithScopePrompt,
                icon: const Icon(Icons.share_rounded),
                label: const Text('Share PDF Report'),
              ),
              OutlinedButton.icon(
                onPressed: _downloadPdfWithScopePrompt,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('Download PDF'),
              ),
              OutlinedButton.icon(
                onPressed: _downloadBackupData,
                icon: const Icon(Icons.download_rounded),
                label: const Text('Download Backup'),
              ),
              OutlinedButton.icon(
                onPressed: _shareBackupData,
                icon: const Icon(Icons.ios_share_rounded),
                label: const Text('Share Backup'),
              ),
              OutlinedButton.icon(
                onPressed: _restoreBackupData,
                icon: const Icon(Icons.restore_rounded),
                label: const Text('Restore Backup (JSON / PDF)'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavBar() {
    return NavigationBar(
      selectedIndex: _navIndex,
      onDestinationSelected: (index) => setState(() => _navIndex = index),
      backgroundColor: AppConstants.white,
      indicatorColor: AppConstants.lightPurple,
      height: 70,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(
            Icons.home_rounded,
            color: AppConstants.primaryPurple,
          ),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.medication_outlined),
          selectedIcon: Icon(
            Icons.medication_rounded,
            color: AppConstants.primaryPurple,
          ),
          label: 'Medications',
        ),
        NavigationDestination(
          icon: Icon(Icons.event_note_outlined),
          selectedIcon: Icon(
            Icons.event_note_rounded,
            color: AppConstants.primaryPurple,
          ),
          label: 'Checkups',
        ),
        NavigationDestination(
          icon: Icon(Icons.notifications_outlined),
          selectedIcon: Icon(
            Icons.notifications_rounded,
            color: AppConstants.primaryPurple,
          ),
          label: 'Reminders',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(
            Icons.person_rounded,
            color: AppConstants.primaryPurple,
          ),
          label: 'Profile',
        ),
      ],
    );
  }

  Widget _buildPermissionBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppConstants.urgentBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppConstants.urgentOrange, width: 1.4),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.notifications_off_rounded,
            size: 26,
            color: AppConstants.urgentOrange,
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text(
              'Enable notification permission so medicine and checkup reminders can alert on time.',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton(
            onPressed: () async {
              await NotificationService.instance.requestPermissions(
                requestExactAlarms: true,
              );
              await _rescheduleOnResume();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.urgentOrange,
              minimumSize: const Size(90, 42),
            ),
            child: const Text('Enable'),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Actions & Navigation
  // ---------------------------------------------------------------------------

  Future<void> _triggerTestNotification() async {
    if (kIsWeb) {
      _showStatusSnack(
        'Web preview active — install app-release.apk on Android for background reminders & alarms.',
      );
      return;
    }
    final ok = await NotificationService.instance.showTestNotification(
      parentName: _selectedParent,
    );
    await _syncNotificationState();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Test notification sent! Check your notification shade.'
              : 'Notification permission is blocked. Please allow notifications in Settings.',
          style: const TextStyle(fontSize: 15.5),
        ),
        backgroundColor: ok
            ? AppConstants.successGreen
            : AppConstants.urgentRed,
        duration: const Duration(seconds: 3),
      ),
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

        // If the uploaded PDF is a Tablet Alert Health & Medicine Report PDF,
        // automatically restore its medicines, checkups, and embedded pages!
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

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              source == 'pdf'
                  ? "PDF prescription saved for $_selectedParent!"
                  : newPaths.length > 1
                  ? "Added ${newPaths.length} prescription pages for $_selectedParent!"
                  : "Prescription page added for $_selectedParent!",
            ),
            backgroundColor: AppConstants.successGreen,
          ),
        );
      }
      return DatabaseService.instance.getParentPrescriptionPaths(
        _selectedParent,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not upload prescription: $e'),
            backgroundColor: AppConstants.urgentRed,
          ),
        );
      }
      return DatabaseService.instance.getParentPrescriptionPaths(
        _selectedParent,
      );
    }
  }

  Future<List<String>> _promptAddPrescriptionPage() async {
    final source = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "Add Prescription for $_selectedParent",
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  size: 30,
                  color: AppConstants.primaryPurple,
                ),
                title: const Text(
                  'Choose Photos from Gallery (1 or more)',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  size: 30,
                  color: AppConstants.primaryPurple,
                ),
                title: const Text(
                  'Take Photo with Camera',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.picture_as_pdf_outlined,
                  size: 30,
                  color: AppConstants.urgentRed,
                ),
                title: const Text(
                  'Insert PDF Prescription',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "Replace Page ${index + 1} ($_selectedParent)",
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  size: 30,
                  color: AppConstants.primaryPurple,
                ),
                title: const Text(
                  'Choose from Gallery',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  size: 30,
                  color: AppConstants.primaryPurple,
                ),
                title: const Text(
                  'Take Photo with Camera',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.picture_as_pdf_outlined,
                  size: 30,
                  color: AppConstants.urgentRed,
                ),
                title: const Text(
                  'Insert PDF Prescription',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not replace page: $e'),
            backgroundColor: AppConstants.urgentRed,
          ),
        );
      }
    }
    return db.getParentPrescriptionPaths(_selectedParent);
  }

  void _showDataAndPdfSheet() {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Download & Share Data',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppConstants.textDark,
                ),
              ),
              const SizedBox(height: 14),
              _SheetOptionTile(
                icon: Icons.share_rounded,
                title: 'Share Health Report (PDF)',
                subtitle:
                    'Send Mom & Dad\'s tablets, checkups & prescriptions via WhatsApp or Email',
                onTap: () {
                  Navigator.pop(ctx);
                  _sharePdfWithScopePrompt();
                },
              ),
              const SizedBox(height: 10),
              _SheetOptionTile(
                icon: Icons.picture_as_pdf_outlined,
                title: 'Download Health Report (PDF)',
                subtitle: 'Save a printable PDF report to Downloads',
                onTap: () {
                  Navigator.pop(ctx);
                  _downloadPdfWithScopePrompt();
                },
              ),
              const SizedBox(height: 10),
              _SheetOptionTile(
                icon: Icons.download_rounded,
                title: 'Download Offline Backup (.json)',
                subtitle:
                    'Save all medicines, checkups, and prescriptions in one backup file',
                onTap: () {
                  Navigator.pop(ctx);
                  _downloadBackupData();
                },
              ),
              const SizedBox(height: 10),
              _SheetOptionTile(
                icon: Icons.restore_rounded,
                title: 'Restore from Backup (.json / .pdf)',
                subtitle:
                    'Import tablets, checkups & prescriptions from a Tablet Alert backup file or exported PDF',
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
        title: const Text(
          'Select Report Scope',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'ALL'),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Both Mom & Dad',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, AppConstants.parentMom),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Mom Only',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, AppConstants.parentDad),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Dad Only',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
              ),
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
        final otherMeds = db.getScheduledMedicinesForParent(
          other,
          date: today,
        );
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
        'Restored ${summary.medicinesRestored} medicines into tablet slots, '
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
        content: Text(message, style: const TextStyle(fontSize: 15.5)),
        backgroundColor: isError
            ? AppConstants.urgentRed
            : AppConstants.successGreen,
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Add Reminder for $_selectedParent',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: AppConstants.textDark,
                  ),
                ),
                const SizedBox(height: 18),
                _SheetOptionTile(
                  icon: Icons.medication_rounded,
                  title: 'Add Medicine',
                  subtitle:
                      'Select Morning, Afternoon, or Night timings & automatic 6-day end-date alerts',
                  onTap: () {
                    Navigator.pop(ctx);
                    _openAddMedicine();
                  },
                ),
                const SizedBox(height: 12),
                _SheetOptionTile(
                  icon: Icons.local_hospital_rounded,
                  title: 'Add Doctor Checkup',
                  subtitle:
                      'Save hospital/doctor appointment with 3-day, 1-day & same-day reminders',
                  onTap: () {
                    Navigator.pop(ctx);
                    _openAddCheckup();
                  },
                ),
                const SizedBox(height: 12),
                _SheetOptionTile(
                  icon: Icons.upload_file_rounded,
                  title: 'Import PDF / Backup Data',
                  subtitle:
                      'Upload a Tablet Alert PDF report or .json backup to add tablets & checkups automatically',
                  onTap: () {
                    Navigator.pop(ctx);
                    _restoreBackupData();
                  },
                ),
              ],
            ),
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
        title: const Text(
          'Delete Checkup?',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Remove "${checkup.checkupTitle}" for ${checkup.parentName}? Its appointment reminders will be cancelled.',
          style: const TextStyle(fontSize: 17),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(fontSize: 17)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.urgentRed,
            ),
            child: const Text('Delete', style: TextStyle(fontSize: 17)),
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

class _SimplePurpleBar extends StatelessWidget {
  const _SimplePurpleBar({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppConstants.deepPurple, AppConstants.primaryPurple],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppConstants.white,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  const _EmptyStateCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppConstants.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppConstants.lavenderBorder, width: 1.4),
      ),
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: AppConstants.lightPurple,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, size: 32, color: AppConstants.primaryPurple),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17.5,
              fontWeight: FontWeight.w700,
              color: AppConstants.textDark,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: AppConstants.textMuted,
            ),
          ),
        ],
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
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppConstants.softLavender,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppConstants.lavenderBorder, width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppConstants.primaryPurple,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, size: 28, color: AppConstants.white),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppConstants.textDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppConstants.textMuted,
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

class _SlotBreakdownCard extends StatelessWidget {
  const _SlotBreakdownCard({
    required this.morningCount,
    required this.eveningCount,
    required this.nightCount,
    this.onTap,
  });

  final int morningCount;
  final int eveningCount;
  final int nightCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: AppConstants.successGreenBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: AppConstants.successGreen.withValues(alpha: 0.2),
            width: 1.2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Today's Tablet Count",
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppConstants.textMuted,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _SlotCountTile(
                    icon: Icons.wb_sunny_outlined,
                    label: 'Morning',
                    count: morningCount,
                    color: AppConstants.urgentOrange,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SlotCountTile(
                    icon: Icons.light_mode_outlined,
                    label: 'Evening',
                    count: eveningCount,
                    color: AppConstants.primaryPurple,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _SlotCountTile(
                    icon: Icons.nights_stay_outlined,
                    label: 'Night',
                    count: nightCount,
                    color: AppConstants.checkupBlueAccent,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SlotCountTile extends StatelessWidget {
  const _SlotCountTile({
    required this.icon,
    required this.label,
    required this.count,
    required this.color,
  });

  final IconData icon;
  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: AppConstants.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(14),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: color),
                const SizedBox(width: 4),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppConstants.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: color,
              ),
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
