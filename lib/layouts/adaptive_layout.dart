import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/responsive/breakpoints.dart';
import 'package:shilphub/layouts/mobile_layout.dart';
import 'package:shilphub/layouts/web_layout.dart';

/// Switches between [MobileLayout] (< 600px) and [WebLayout] (>= 600px)
/// using viewport size instead of platform checks.
class AdaptiveLayout extends StatelessWidget {
  const AdaptiveLayout({
    super.key,
    required this.currentLocation,
    required this.child,
  });

  final String currentLocation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.mobile) {
          return MobileLayout(currentLocation: currentLocation, child: child);
        }
        return WebLayout(currentLocation: currentLocation, child: child);
      },
    );
  }
}
