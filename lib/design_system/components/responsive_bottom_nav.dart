import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/constants.dart';
import '../motion/app_motion.dart';

/// Destination descriptor shared by mobile floating pill bar and side rail.
class AppNavItem {
  const AppNavItem({
    required this.label,
    required this.icon,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final int badgeCount;
}

/// Primary 5-tab destinations for Tablet Alert.
const List<AppNavItem> kPrimaryNavItems = [
  AppNavItem(label: 'Home', icon: FLucideIcons.house),
  AppNavItem(label: 'Medications', icon: FLucideIcons.pill),
  AppNavItem(label: 'Checkups', icon: FLucideIcons.calendarDays),
  AppNavItem(label: 'Reminders', icon: FLucideIcons.bell),
  AppNavItem(label: 'Profile', icon: FLucideIcons.user),
];

/// Distinctive deep-green floating bottom navigation pill inspired by the
/// Organic Clinical Minimalism reference: muted white inactive icons, sleek
/// Electric Lime active indicator, smooth sliding pill transition, and compact
/// height so content stays spacious.
class FloatingBottomNavBar extends StatelessWidget {
  const FloatingBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    this.items = kPrimaryNavItems,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final List<AppNavItem> items;

  void _handleTap(int index) {
    if (index == selectedIndex) return;
    if (!kIsWeb) HapticFeedback.selectionClick();
    onSelect(index);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final dur = AppMotion.duration(context, AppMotion.normal);
    final count = items.length;
    final alignmentX = count <= 1
        ? 0.0
        : -1.0 + (2.0 * selectedIndex / (count - 1));

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          6,
          AppSpacing.md,
          bottomInset > 0 ? 4 : 12,
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              height: 60,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.forestGreen,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: AppColors.borderOnDark,
                  width: 1,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x241D3028),
                    blurRadius: 18,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  // Smooth sliding active rounded pill behind active destination
                  AnimatedAlign(
                    duration: dur,
                    curve: AppMotion.easeStandard,
                    alignment: Alignment(alignmentX, 0),
                    child: FractionallySizedBox(
                      widthFactor: 1 / count,
                      heightFactor: 1.0,
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: AppColors.forestSurfaceElevated,
                          borderRadius: BorderRadius.circular(22),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: List.generate(items.length, (index) {
                      final item = items[index];
                      final active = index == selectedIndex;

                      return Expanded(
                        child: Semantics(
                          button: true,
                          selected: active,
                          label: item.label,
                          child: Tooltip(
                            message: item.label,
                            child: InkWell(
                            onTap: () => _handleTap(index),
                            borderRadius: BorderRadius.circular(22),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                AnimatedScale(
                                  scale: active ? 1.08 : 1.0,
                                  duration: dur,
                                  curve: AppMotion.easeStandard,
                                  child: Icon(
                                    item.icon,
                                    size: 19,
                                    color: active
                                        ? AppColors.electricLime
                                        : AppColors.textOnDark.withValues(
                                            alpha: 0.62,
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 2.5),
                                AnimatedContainer(
                                  duration: dur,
                                  curve: AppMotion.easeStandard,
                                  width: active ? 4 : 0,
                                  height: active ? 4 : 0,
                                  decoration: const BoxDecoration(
                                    color: AppColors.electricLime,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ),
                            ),
                          ),
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Refined warm-white side navigation rail for wide tablet/desktop layouts
/// (>= 960px), keeping visual harmony with the Forest Green & Electric Lime identity.
class AppSideNavRail extends StatelessWidget {
  const AppSideNavRail({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    this.items = kPrimaryNavItems,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final List<AppNavItem> items;

  @override
  Widget build(BuildContext context) {
    final dur = AppMotion.duration(context, AppMotion.fast);

    return Container(
      width: 224,
      decoration: const BoxDecoration(
        color: AppColors.forestGreen,
        border: Border(
          right: BorderSide(color: AppColors.borderOnDark, width: 1),
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        AppConstants.appLogoAsset,
                        width: 32,
                        height: 32,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        AppConstants.appName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textOnDark,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: Text(
                  'CARE PLAN',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: AppColors.textOnDarkMuted,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              ...List.generate(items.length, (index) {
                final item = items[index];
                final active = index == selectedIndex;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Semantics(
                    button: true,
                    selected: active,
                    label: item.label,
                    child: InkWell(
                      onTap: () => onSelect(index),
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: dur,
                        curve: AppMotion.easeStandard,
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.forestSurfaceElevated
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              item.icon,
                              size: 18.5,
                              color: active
                                  ? AppColors.electricLime
                                  : AppColors.textOnDarkMuted,
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: AnimatedDefaultTextStyle(
                                duration: dur,
                                curve: AppMotion.easeStandard,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active
                                      ? AppColors.textOnDark
                                      : AppColors.textOnDarkMuted,
                                  letterSpacing: -0.1,
                                ),
                                child: Text(item.label),
                              ),
                            ),
                            AnimatedScale(
                              scale: active ? 1.0 : 0.0,
                              duration: dur,
                              curve: AppMotion.easeStandard,
                              child: Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: AppColors.electricLime,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.deepGreen,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderOnDark),
                ),
                child: const Row(
                  children: [
                    Icon(
                      FLucideIcons.shieldCheck,
                      size: 15,
                      color: AppColors.softLime,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '100% offline\nPrivate on device',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: AppColors.textOnDarkMuted,
                          fontWeight: FontWeight.w500,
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
    );
  }
}
