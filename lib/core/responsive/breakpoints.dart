import 'package:material_ui/material_ui.dart';

/// Shared responsive breakpoints matching the ShilpHub architecture spec:
/// - Mobile: < 600 logical px
/// - Tablet: 600–1023 logical px
/// - Desktop: >= 1024 logical px
abstract final class Breakpoints {
  static const double mobile = 600;
  static const double desktop = 1024;

  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < mobile;

  static bool isTablet(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= mobile && width < desktop;
  }

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktop;

  static int gridColumns(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 1160) return 3;
    if (width >= mobile) return 2;
    return 1;
  }

  static EdgeInsets pagePadding(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (width >= desktop) {
      return const EdgeInsets.symmetric(horizontal: 32, vertical: 32);
    }
    if (width >= mobile) {
      return const EdgeInsets.symmetric(horizontal: 24, vertical: 24);
    }
    return const EdgeInsets.symmetric(horizontal: 16, vertical: 20);
  }
}
