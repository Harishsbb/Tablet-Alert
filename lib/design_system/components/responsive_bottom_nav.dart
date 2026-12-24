import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/constants.dart';
import '../motion/app_motion.dart';

/// Destination descriptor shared by mobile bottom bar and tablet/web side rail.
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

/// Light, refined bottom navigation bar with a smooth sliding Electric Lime
/// top indicator bar, gentle icon scale transition, and crisp hairline border.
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
    final alignmentX = count <= 1 ? 0.0 : -1.0 + (2.0 * selectedIndex / (count - 1));

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: 62,
        child: Stack(
          children: [
            // Smooth sliding Electric Lime top indicator bar
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: AnimatedAlign(
                duration: dur,
                curve: AppMotion.easeStandard,
                alignment: Alignment(alignmentX, 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / count,
                  child: Center(
                    child: Container(
                      height: 2.5,
                      width: 24,
                      decoration: BoxDecoration(
                        color: AppColors.electricLime,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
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
                    child: InkWell(
                      onTap: () => _handleTap(index),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(height: 4),
                          AnimatedScale(
                            scale: active ? 1.06 : 1.0,
                            duration: dur,
                            curve: AppMotion.easeStandard,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(
                                  item.icon,
                                  size: 20,
                                  color: active
                                      ? AppColors.forestGreen
                                      : AppColors.textDisabled,
                                ),
                                if (item.badgeCount > 0)
                                  Positioned(
                                    right: -5,
                                    top: -3,
                                    child: Container(
                                      width: 8,
                                      height: 8,
                                      decoration: const BoxDecoration(
                                        color: AppColors.error,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: AnimatedDefaultTextStyle(
                              duration: dur,
                              curve: AppMotion.easeStandard,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: active
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: active
                                    ? AppColors.forestGreen
                                    : AppColors.textSecondary,
                                letterSpacing: -0.1,
                              ),
                              child: Text(item.label, maxLines: 1),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

/// Refined warm-white side navigation rail for wide tablet/desktop layouts
/// (>= 960px), with smooth active background transition and lime dot.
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
      width: 220,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          right: BorderSide(color: AppColors.border, width: 1),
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
                      borderRadius: BorderRadius.circular(9),
                      child: Image.asset(
                        AppConstants.appLogoAsset,
                        width: 30,
                        height: 30,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 9),
                    const Expanded(
                      child: Text(
                        AppConstants.appName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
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
                    letterSpacing: 0.9,
                    color: AppColors.textDisabled,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              ...List.generate(items.length, (index) {
                final item = items[index];
                final active = index == selectedIndex;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Semantics(
                    button: true,
                    selected: active,
                    label: item.label,
                    child: InkWell(
                      onTap: () => onSelect(index),
                      borderRadius: BorderRadius.circular(10),
                      child: AnimatedContainer(
                        duration: dur,
                        curve: AppMotion.easeStandard,
                        constraints: const BoxConstraints(minHeight: 42),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.limeTint
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              item.icon,
                              size: 18,
                              color: active
                                  ? AppColors.forestGreen
                                  : AppColors.textSecondary,
                            ),
                            const SizedBox(width: 10),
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
                                      ? AppColors.forestGreen
                                      : AppColors.textSecondary,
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
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: Row(
                  children: [
                    Icon(
                      FLucideIcons.shieldCheck,
                      size: 14,
                      color: AppColors.success,
                    ),
                    SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'Stored privately offline',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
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
