import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../utils/constants.dart';
import '../motion/app_motion.dart';

/// Polished Mom/Dad patient-profile switcher featuring:
/// - Smooth sliding pill indicator between Mom and Dad
/// - Subtle avatar pulse scale (1.0 → 1.08 → 1.0) on selection change
/// - Clear Electric Lime selection ring around the active patient
/// - Tasteful dimming on the inactive patient without looking disabled
/// - Subtle Android haptic feedback on selection change
class ParentProfileSwitcher extends StatefulWidget {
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
  State<ParentProfileSwitcher> createState() => _ParentProfileSwitcherState();
}

class _ParentProfileSwitcherState extends State<ParentProfileSwitcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseScale;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _pulseScale = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.08).chain(
          CurveTween(curve: Curves.easeOutCubic),
        ),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.08, end: 1.0).chain(
          CurveTween(curve: Curves.easeInOutCubic),
        ),
        weight: 55,
      ),
    ]).animate(_pulseController);
  }

  @override
  void didUpdateWidget(covariant ParentProfileSwitcher oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedParent != widget.selectedParent &&
        !AppMotion.reduceMotion(context)) {
      _pulseController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _handleSelect(String parent) {
    if (parent == widget.selectedParent) return;
    if (!kIsWeb) {
      HapticFeedback.selectionClick();
    }
    if (!AppMotion.reduceMotion(context)) {
      _pulseController.forward(from: 0);
    }
    widget.onChanged(parent);
  }

  @override
  Widget build(BuildContext context) {
    final trackBg = widget.darkSurface
        ? AppColors.deepGreen
        : AppColors.surfaceMuted;
    final trackBorder = widget.darkSurface
        ? AppColors.borderOnDark
        : AppColors.border;
    final selectedIndex = AppConstants.parents
        .indexOf(widget.selectedParent)
        .clamp(0, AppConstants.parents.length - 1);
    final slideDur = AppMotion.duration(context, AppMotion.normal);
    final pillColor = widget.darkSurface
        ? AppColors.forestSurfaceElevated
        : AppColors.surface;
    final pillBorderColor = widget.darkSurface
        ? AppColors.electricLime.withValues(alpha: 0.5)
        : AppColors.borderStrong;

    final trackHeight = widget.compact ? 42.0 : 48.0;

    final switcher = Container(
      height: trackHeight,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        border: Border.all(color: trackBorder, width: 1),
      ),
      child: Stack(
        children: [
          // Smoothly sliding active indicator pill
          AnimatedAlign(
            duration: slideDur,
            curve: AppMotion.easeStandard,
            alignment: selectedIndex == 0
                ? Alignment.centerLeft
                : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1.0,
              child: Container(
                decoration: BoxDecoration(
                  color: pillColor,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  border: Border.all(color: pillBorderColor, width: 1),
                  boxShadow: widget.darkSurface
                      ? null
                      : const [
                          BoxShadow(
                            color: AppColors.shadow,
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                ),
              ),
            ),
          ),
          // Patient buttons row sitting cleanly above the sliding pill
          Row(
            children: AppConstants.parents.map((parent) {
              final isSelected = widget.selectedParent == parent;
              final avatarAsset = parent == AppConstants.parentMom
                  ? AppConstants.momAvatarAsset
                  : AppConstants.dadAvatarAsset;

              final labelColor = isSelected
                  ? (widget.darkSurface
                        ? AppColors.textOnDark
                        : AppColors.textPrimary)
                  : (widget.darkSurface
                        ? AppColors.textOnDarkMuted
                        : AppColors.textSecondary);

              final avatar = AnimatedContainer(
                duration: slideDur,
                curve: AppMotion.easeStandard,
                padding: const EdgeInsets.all(1.8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected
                        ? AppColors.electricLime
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: CircleAvatar(
                  radius: widget.compact ? 11 : 13,
                  backgroundColor: AppColors.surfaceMuted,
                  backgroundImage: AssetImage(avatarAsset),
                ),
              );

              return Expanded(
                child: Semantics(
                  button: true,
                  selected: isSelected,
                  label: '$parent profile',
                  child: InkWell(
                    onTap: () => _handleSelect(parent),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                    child: AnimatedOpacity(
                      duration: slideDur,
                      curve: AppMotion.easeStandard,
                      opacity: isSelected ? 1.0 : 0.68,
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: widget.compact ? 10 : 12,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isSelected)
                                ScaleTransition(
                                  scale: _pulseScale,
                                  child: avatar,
                                )
                              else
                                avatar,
                              const SizedBox(width: 7),
                              Flexible(
                                child: AnimatedDefaultTextStyle(
                                  duration: slideDur,
                                  curve: AppMotion.easeStandard,
                                  style: TextStyle(
                                    fontSize: widget.compact ? 13.5 : 14,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: labelColor,
                                    letterSpacing: -0.1,
                                  ),
                                  child: Text(
                                    parent,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );

    return widget.compact ? SizedBox(width: 204, child: switcher) : switcher;
  }
}
