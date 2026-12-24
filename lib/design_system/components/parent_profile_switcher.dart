import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/constants.dart';

/// Refined patient-profile switcher designed for Mom & Dad care switching.
/// Compact, tactile, hairline-bordered with crisp circular avatars and an
/// understated active indicator (no clunky full-width dark pill bar).
class ParentProfileSwitcher extends StatelessWidget {
  const ParentProfileSwitcher({
    super.key,
    required this.selectedParent,
    required this.onChanged,
    this.darkSurface = false,
    this.compact = false,
  });

  final String selectedParent;
  final ValueChanged<String> onChanged;
  final bool darkSurface;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final trackBg = darkSurface ? AppColors.deepGreen : AppColors.surfaceMuted;
    final trackBorder = darkSurface
        ? AppColors.borderOnDark
        : AppColors.border;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: Border.all(color: trackBorder, width: 1),
      ),
      child: Row(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: AppConstants.parents.map((parent) {
          final isSelected = selectedParent == parent;
          final avatarAsset = parent == AppConstants.parentMom
              ? AppConstants.momAvatarAsset
              : AppConstants.dadAvatarAsset;

          final pillColor = isSelected
              ? (darkSurface ? AppColors.forestSurfaceElevated : AppColors.surface)
              : Colors.transparent;
          final labelColor = isSelected
              ? (darkSurface ? AppColors.textOnDark : AppColors.textPrimary)
              : (darkSurface ? AppColors.textOnDarkMuted : AppColors.textSecondary);

          final item = Semantics(
            button: true,
            selected: isSelected,
            label: '$parent profile',
            child: InkWell(
              onTap: () => onChanged(parent),
              borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                constraints: BoxConstraints(
                  minHeight: compact ? 38 : 42,
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 12 : 14,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: pillColor,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  border: isSelected
                      ? Border.all(
                          color: darkSurface
                              ? AppColors.electricLime.withValues(alpha: 0.5)
                              : AppColors.borderStrong,
                          width: 1,
                        )
                      : null,
                  boxShadow: isSelected && !darkSurface
                      ? const [
                          BoxShadow(
                            color: AppColors.shadow,
                            blurRadius: 6,
                            offset: Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(1.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isSelected
                              ? AppColors.electricLime
                              : Colors.transparent,
                          width: 1.6,
                        ),
                      ),
                      child: CircleAvatar(
                        radius: compact ? 11 : 12.5,
                        backgroundColor: AppColors.surfaceMuted,
                        backgroundImage: AssetImage(avatarAsset),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      parent,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 13.5 : 14,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: labelColor,
                        letterSpacing: -0.1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );

          return compact ? item : Expanded(child: item);
        }).toList(),
      ),
    );
  }
}
