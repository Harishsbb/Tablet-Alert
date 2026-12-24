import 'package:flutter_svg/flutter_svg.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_typography.dart';
import 'app_surface_card.dart';

/// Clean, editorial empty-state card featuring optional custom SVG artwork
/// (falls back to a crisp Lucide icon when no illustration is provided).
class AccessibleEmptyState extends StatelessWidget {
  const AccessibleEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.illustrationAsset,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String? illustrationAsset;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return AppSurfaceCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (illustrationAsset != null)
            ExcludeSemantics(
              child: SvgPicture.asset(
                illustrationAsset!,
                width: 118,
                height: 98,
                fit: BoxFit.contain,
              ),
            )
          else
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.limeTint,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(
                  color: AppColors.electricLime.withValues(alpha: 0.4),
                ),
              ),
              child: Icon(icon, size: 24, color: AppColors.forestGreen),
            ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTypography.subtitle,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTypography.bodyMuted,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.md),
            FButton(
              onPress: onAction,
              prefix: const Icon(FLucideIcons.plus, size: 16),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
