import 'package:material_ui/material_ui.dart';

/// Centralized motion tokens and reusable, reduced-motion-aware animation
/// primitives for Tablet Alert's calm healthcare UX.
class AppMotion {
  AppMotion._();

  static const Duration instant = Duration(milliseconds: 110);
  static const Duration fast = Duration(milliseconds: 170);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration patientSwitch = Duration(milliseconds: 290);
  static const Duration pageTransition = Duration(milliseconds: 250);
  static const Duration staggerStep = Duration(milliseconds: 45);

  static const Curve easeStandard = Curves.easeOutCubic;
  static const Curve easeEmphasized = Curves.easeInOutCubic;

  /// Returns true when the OS/user requested reduced motion.
  static bool reduceMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  /// Resolves [duration] to [Duration.zero] when reduced motion is enabled.
  static Duration duration(BuildContext context, Duration duration) {
    return reduceMotion(context) ? Duration.zero : duration;
  }
}

/// Atomic patient content transition: smoothly fades and lifts the active
/// patient's view on every [patientKey] change. Uses a single child +
/// [AnimationController] so rapid Mom → Dad → Mom taps never produce duplicate
/// keys, overlapping ghost trees, or mixed patient data.
class PatientContentTransition extends StatefulWidget {
  const PatientContentTransition({
    super.key,
    required this.patientKey,
    required this.child,
    this.offsetY = 7,
  });

  final String patientKey;
  final Widget child;
  final double offsetY;

  @override
  State<PatientContentTransition> createState() =>
      _PatientContentTransitionState();
}

class _PatientContentTransitionState extends State<PatientContentTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _translateY;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.patientSwitch,
      value: 1.0,
    );
    _opacity = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.easeStandard,
    );
    _translateY = Tween<double>(
      begin: widget.offsetY,
      end: 0,
    ).animate(_opacity);
  }

  @override
  void didUpdateWidget(covariant PatientContentTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.patientKey != widget.patientKey) {
      if (AppMotion.reduceMotion(context)) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _opacity.value,
        child: Transform.translate(
          offset: Offset(0, _translateY.value),
          child: child,
        ),
      ),
    );
  }
}

/// Subtle fade + vertical rise entrance for key dashboard sections on load.
class SubtleEntrance extends StatefulWidget {
  const SubtleEntrance({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offsetY = 8,
  });

  final Widget child;
  final Duration delay;
  final double offsetY;

  @override
  State<SubtleEntrance> createState() => _SubtleEntranceState();
}

class _SubtleEntranceState extends State<SubtleEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _translateY;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppMotion.normal,
    );
    _opacity = CurvedAnimation(
      parent: _controller,
      curve: AppMotion.easeStandard,
    );
    _translateY = Tween<double>(
      begin: widget.offsetY,
      end: 0,
    ).animate(_opacity);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (AppMotion.reduceMotion(context)) {
      _controller.value = 1;
      return;
    }

    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _opacity.value,
        child: Transform.translate(
          offset: Offset(0, _translateY.value),
          child: child,
        ),
      ),
    );
  }
}

/// Restrained press-down scale feedback (1.0 → 0.975) for primary interactive
/// surfaces and CTAs without bouncy overshoot.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.enabled = true,
    this.pressedScale = 0.975,
  });

  final Widget child;
  final bool enabled;
  final double pressedScale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final dur = AppMotion.duration(context, AppMotion.instant);
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: dur,
        curve: AppMotion.easeStandard,
        child: widget.child,
      ),
    );
  }
}

/// Smoothly animates integer counts (dose totals, slot counts, medicine counts)
/// instead of snapping abruptly when switching patients or updating data.
class AnimatedCounter extends StatelessWidget {
  const AnimatedCounter({
    super.key,
    required this.value,
    required this.builder,
  });

  final int value;
  final Widget Function(BuildContext context, int animatedValue) builder;

  @override
  Widget build(BuildContext context) {
    final dur = AppMotion.duration(context, AppMotion.normal);
    if (dur == Duration.zero) {
      return builder(context, value);
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value.toDouble()),
      duration: dur,
      curve: AppMotion.easeStandard,
      builder: (context, animated, _) => builder(context, animated.round()),
    );
  }
}

/// Lightweight clinical page route featuring a subtle fade + gentle slide.
/// Preserves standard Android back navigation and collapses under reduced motion.
class ClinicalPageRoute<T> extends PageRouteBuilder<T> {
  ClinicalPageRoute({required WidgetBuilder builder, super.settings})
    : super(
        transitionDuration: AppMotion.pageTransition,
        reverseTransitionDuration: AppMotion.fast,
        pageBuilder: (context, animation, secondaryAnimation) =>
            builder(context),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (AppMotion.reduceMotion(context)) {
            return child;
          }
          final curved = CurvedAnimation(
            parent: animation,
            curve: AppMotion.easeStandard,
            reverseCurve: Curves.easeInCubic,
          );
          final slide = Tween<Offset>(
            begin: const Offset(0.035, 0),
            end: Offset.zero,
          ).animate(curved);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: slide,
              child: child,
            ),
          );
        },
      );
}
