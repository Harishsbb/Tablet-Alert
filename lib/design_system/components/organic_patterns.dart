import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../motion/app_motion.dart';

/// Decorative organic SVG pattern paths. Always wrapped in [IgnorePointer] and
/// [ExcludeSemantics] so artwork never affects readability or touch targets.
class AppSvgAssets {
  AppSvgAssets._();

  static const String patternDark = 'assets/patterns/organic_capsules_dark.svg';
  static const String patternLime = 'assets/patterns/organic_capsules_lime.svg';
  static const String emptyMeds = 'assets/illustrations/empty_meds.svg';
  static const String emptyCheckups = 'assets/illustrations/empty_checkups.svg';
  static const String emptyReminders = 'assets/illustrations/empty_reminders.svg';
  static const String allDone = 'assets/illustrations/all_done.svg';
}

/// Subtle corner SVG artwork layered inside Forest-green header/focal surfaces.
class OrganicCornerPattern extends StatelessWidget {
  const OrganicCornerPattern({
    super.key,
    required this.assetPath,
    this.width = 220,
    this.opacity = 1.0,
  });

  final String assetPath;
  final double width;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Opacity(
          opacity: opacity,
          child: SvgPicture.asset(
            assetPath,
            width: width,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}

/// Minimal animated circular progress ring visualizing **real Hive-logged**
/// doses for the selected day (e.g. `1 / 3` logged). Never fabricates metrics.
class DoseProgressRing extends StatelessWidget {
  const DoseProgressRing({
    super.key,
    required this.logged,
    required this.total,
    this.size = 54,
  });

  final int logged;
  final int total;
  final double size;

  @override
  Widget build(BuildContext context) {
    final targetProgress = total <= 0 ? 0.0 : (logged / total).clamp(0.0, 1.0);
    final dur = AppMotion.duration(context, AppMotion.normal);

    return Semantics(
      label: total <= 0
          ? 'No doses scheduled today'
          : '$logged of $total doses logged today',
      child: SizedBox(
        width: size,
        height: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: targetProgress),
          duration: dur,
          curve: AppMotion.easeStandard,
          builder: (context, progress, _) {
            return Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: size,
                  height: size,
                  child: CircularProgressIndicator(
                    value: 1.0,
                    strokeWidth: 4.5,
                    color: AppColors.borderOnDark,
                  ),
                ),
                SizedBox(
                  width: size,
                  height: size,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 4.5,
                    strokeCap: StrokeCap.round,
                    color: AppColors.electricLime,
                  ),
                ),
                Text(
                  total <= 0 ? '0' : '$logged/$total',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textOnDark,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
