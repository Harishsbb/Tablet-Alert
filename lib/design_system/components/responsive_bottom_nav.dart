import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/constants.dart';

/// Destination descriptor shared by mobile floating bottom navigation and
/// tablet/desktop navigation rail.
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

/// Forest-green floating bottom navigation bar inspired by the official
/// Tablet Alert visual direction: white inactive icons, Electric Lime active
/// pill highlight, clear labels, and >=48dp touch targets.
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

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        bottomInset + AppSpacing.floatingNavBottomOffset,
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            height: AppSpacing.floatingNavHeight,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: AppColors.forestGreen,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: AppColors.borderOnDark,
                width: 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.navShadow,
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(items.length, (index) {
                final item = items[index];
                final active = index == selectedIndex;

                return Expanded(
                  child: Semantics(
                    button: true,
                    selected: active,
                    label: item.label,
                    child: InkWell(
                      onTap: () => onSelect(index),
                      borderRadius: BorderRadius.circular(18),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutCubic,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.forestSurfaceElevated
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Icon(
                                  item.icon,
                                  size: 20,
                                  color: active
                                      ? AppColors.electricLime
                                      : AppColors.textOnDark.withValues(
                                          alpha: 0.72,
                                        ),
                                ),
                                if (item.badgeCount > 0)
                                  Positioned(
                                    right: -6,
                                    top: -4,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.error,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        item.badgeCount > 9
                                            ? '9+'
                                            : '${item.badgeCount}',
                                        style: const TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textOnDark,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                item.label,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active
                                      ? AppColors.electricLime
                                      : AppColors.textOnDark.withValues(
                                          alpha: 0.78,
                                        ),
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
            ),
          ),
        ),
      ),
    );
  }
}

/// Forest-green adaptive side navigation rail shown on wide tablet/web screens
/// (>= 960px) so layouts never simply stretch phone chrome across wide displays.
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
    return Container(
      width: 224,
      color: AppColors.deepGreen,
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
                        width: 34,
                        height: 34,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    const Expanded(
                      child: Text(
                        AppConstants.appName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textOnDark,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              ...List.generate(items.length, (index) {
                final item = items[index];
                final active = index == selectedIndex;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Semantics(
                    button: true,
                    selected: active,
                    label: item.label,
                    child: InkWell(
                      onTap: () => onSelect(index),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        constraints: const BoxConstraints(
                          minHeight: AppSpacing.minTouchTarget,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.forestSurfaceElevated
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusMd,
                          ),
                          border: active
                              ? Border.all(
                                  color: AppColors.electricLime.withValues(
                                    alpha: 0.45,
                                  ),
                                )
                              : null,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              item.icon,
                              size: 19,
                              color: active
                                  ? AppColors.electricLime
                                  : AppColors.textOnDarkMuted,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active
                                      ? AppColors.textOnDark
                                      : AppColors.textOnDarkMuted,
                                ),
                              ),
                            ),
                            if (active)
                              Container(
                                width: 6,
                                height: 6,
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
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: AppColors.forestGreen,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                  border: Border.all(color: AppColors.borderOnDark),
                ),
                child: const Row(
                  children: [
                    Icon(
                      FLucideIcons.shieldCheck,
                      size: 16,
                      color: AppColors.softLime,
                    ),
                    SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Offline-first\nLocal storage',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.3,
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
