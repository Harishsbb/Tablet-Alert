import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/constants.dart';

/// Accessible Mom/Dad segmented profile switcher used across the dashboard,
/// medication list, checkups, and add/edit forms.
class ParentProfileSwitcher extends StatelessWidget {
  const ParentProfileSwitcher({
    super.key,
    required this.selectedParent,
    required this.onChanged,
    this.darkSurface = false,
  });

  final String selectedParent;
  final ValueChanged<String> onChanged;
  final bool darkSurface;

  @override
  Widget build(BuildContext context) {
    final containerBg = darkSurface
        ? AppColors.deepGreen
        : AppColors.surface;
    final containerBorder = darkSurface
        ? AppColors.borderOnDark
        : AppColors.border;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: containerBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: Border.all(color: containerBorder, width: 1.1),
      ),
      child: Row(
        children: AppConstants.parents.map((parent) {
          final isSelected = selectedParent == parent;
          final avatarAsset = parent == AppConstants.parentMom
              ? AppConstants.momAvatarAsset
              : AppConstants.dadAvatarAsset;

          final pillColor = isSelected
              ? (darkSurface ? AppColors.electricLime : AppColors.forestGreen)
              : Colors.transparent;
          final labelColor = isSelected
              ? (darkSurface ? AppColors.textOnLime : AppColors.textOnDark)
              : (darkSurface ? AppColors.textOnDark : AppColors.textPrimary);

          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              label: '$parent profile',
              child: InkWell(
                onTap: () => onChanged(parent),
                borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: pillColor,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? (darkSurface
                                      ? AppColors.forestGreen.withValues(alpha: 0.25)
                                      : AppColors.electricLime)
                                : AppColors.border,
                            width: 1.6,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor: AppColors.surfaceMuted,
                          backgroundImage: AssetImage(avatarAsset),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Flexible(
                        child: Text(
                          parent,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: labelColor,
                          ),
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
}
