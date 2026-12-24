import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/constants.dart';

/// Compact, unmistakable patient identity badge showing Mom or Dad's avatar
/// and name so caregivers never accidentally edit or delete the wrong profile.
class PatientIdentityPill extends StatelessWidget {
  const PatientIdentityPill({
    super.key,
    required this.parentName,
    this.darkSurface = false,
  });

  final String parentName;
  final bool darkSurface;

  @override
  Widget build(BuildContext context) {
    final avatarAsset = parentName == AppConstants.parentMom
        ? AppConstants.momAvatarAsset
        : AppConstants.dadAvatarAsset;

    return Semantics(
      label: 'Patient: $parentName',
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
        decoration: BoxDecoration(
          color: darkSurface
              ? AppColors.forestSurfaceElevated
              : AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          border: Border.all(
            color: darkSurface ? AppColors.borderOnDark : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(1),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.electricLime, width: 1.4),
              ),
              child: CircleAvatar(
                radius: 10,
                backgroundColor: AppColors.surface,
                backgroundImage: AssetImage(avatarAsset),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              parentName,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: darkSurface
                    ? AppColors.textOnDark
                    : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
