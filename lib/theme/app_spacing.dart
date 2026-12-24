/// 4dp-based spacing, corner-radius, touch-target, and responsive breakpoint tokens.
class AppSpacing {
  AppSpacing._();

  // Base 4dp spacing scale
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;

  // Consistent corner radii
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusCard = 16;
  static const double radiusLg = 18;
  static const double radiusHeader = 22;
  static const double radiusPill = 999;

  // Accessibility minimum touch targets
  static const double minTouchTarget = 48;
  static const double buttonHeight = 48;
  static const double buttonHeightLg = 52;

  // Refined light bottom navigation clearance
  static const double floatingNavHeight = 62;
  static const double floatingNavBottomOffset = 0;
  static const double floatingNavClearance = 32;

  // Responsive breakpoints
  static const double tabletBreakpoint = 640;
  static const double desktopBreakpoint = 960;
  static const double maxContentWidth = 1040;
  static const double maxFormWidth = 720;
  static const double maxListWidth = 880;
}
