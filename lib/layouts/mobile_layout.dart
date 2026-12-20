import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/widgets/app_logo.dart';
import 'package:shilphub/providers/app_providers.dart';

/// Native-style mobile layout with top AppBar, SafeArea, and 5-tab bottom
/// navigation: Home, Marketplace, Jobs, Chat, Profile.
class MobileLayout extends ConsumerWidget {
  const MobileLayout({
    super.key,
    required this.currentLocation,
    required this.child,
  });

  final String currentLocation;
  final Widget child;

  int get _selectedIndex {
    if (currentLocation == RoutePaths.home) return 0;
    if (currentLocation.startsWith(RoutePaths.marketplace) ||
        currentLocation.startsWith(RoutePaths.workers) ||
        currentLocation.startsWith(RoutePaths.materials) ||
        currentLocation.startsWith(RoutePaths.suppliers) ||
        currentLocation.startsWith(RoutePaths.equipment)) {
      return 1;
    }
    if (currentLocation.startsWith(RoutePaths.jobs)) return 2;
    if (currentLocation.startsWith(RoutePaths.chat)) return 3;
    if (currentLocation.startsWith(RoutePaths.profile) ||
        currentLocation.startsWith(RoutePaths.orders) ||
        currentLocation.startsWith(RoutePaths.rentals)) {
      return 4;
    }
    return 0;
  }

  void _onTapTab(BuildContext context, int index) {
    switch (index) {
      case 0:
        context.go(RoutePaths.home);
      case 1:
        context.go(RoutePaths.marketplace);
      case 2:
        context.go(RoutePaths.jobs);
      case 3:
        context.go(RoutePaths.chat);
      case 4:
        context.go(RoutePaths.profile);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = ref.watch(themeModeProvider) == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          onTap: () => context.go(RoutePaths.home),
          child: const AppLogo(size: 30),
        ),
        actions: [
          IconButton(
            tooltip: isDark ? 'Light mode' : 'Dark mode',
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              size: 20,
            ),
          ),
        ],
      ),
      body: SafeArea(child: child),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) => _onTapTab(context, index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront_rounded),
            label: 'Market',
          ),
          NavigationDestination(
            icon: Icon(Icons.work_outline_rounded),
            selectedIcon: Icon(Icons.work_rounded),
            label: 'Jobs',
          ),
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline_rounded),
            selectedIcon: Icon(Icons.chat_bubble_rounded),
            label: 'Chat',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
