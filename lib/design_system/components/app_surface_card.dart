import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';

/// Foundational white content surface composing Forui's [FCard] with
/// Clinical Minimalism borders, 16dp radius, and subtle ambient elevation.
class AppSurfaceCard extends StatelessWidget {
  const AppSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.backgroundColor = AppColors.surface,
    this.borderColor = AppColors.border,
    this.borderRadius = AppSpacing.radiusCard,
    this.onTap,
    this.semanticsLabel,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color backgroundColor;
  final Color borderColor;
  final double borderRadius;
  final VoidCallback? onTap;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final inner = Padding(padding: padding, child: child);

    final card = Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 12,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: FCard(
        style: .delta(
          decoration: .value(
            ShapeDecoration(
              color: backgroundColor,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: BorderSide(color: borderColor, width: 1.1),
              ),
            ),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? inner
            : Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: radius,
                  child: inner,
                ),
              ),
      ),
    );

    if (semanticsLabel != null) {
      return Semantics(
        button: onTap != null,
        label: semanticsLabel,
        child: card,
      );
    }
    return card;
  }
}
