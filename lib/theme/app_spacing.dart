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

  // Consistent card corner radii (14–18dp primary range)
  static const double radiusSm = 10;
  static const double radiusMd = 14;
  static const double radiusCard = 16;
  static const double radiusLg = 18;
  static const double radiusHeader = 26;
  static const double radiusPill = 999;

  // Accessibility minimum touch targets
  static const double minTouchTarget = 48;
  static const double buttonHeight = 52;
  static const double buttonHeightLg = 56;

  // Floating bottom navigation dimensions
  static const double floatingNavHeight = 68;
  static const double floatingNavBottomOffset = 14;
  static const double floatingNavClearance = 104;

  // Responsive breakpoints
  static const double tabletBreakpoint = 640;
  static const double desktopBreakpoint = 1024;
  static const double maxContentWidth = 1120;
  static const double maxFormWidth = 760;
  static const double maxListWidth = 960;
}
