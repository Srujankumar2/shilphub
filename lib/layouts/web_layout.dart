import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_logo.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';

class _NavTarget {
  const _NavTarget(this.label, this.path);

  final String label;
  final String path;
}

const _primaryNav = <_NavTarget>[
  _NavTarget('Workers', RoutePaths.workers),
  _NavTarget('Jobs', RoutePaths.jobs),
  _NavTarget('Materials', RoutePaths.materials),
  _NavTarget('Suppliers', RoutePaths.suppliers),
  _NavTarget('Equipment', RoutePaths.equipment),
];

const _secondaryNav = <_NavTarget>[
  _NavTarget('Rentals', RoutePaths.rentals),
  _NavTarget('Orders', RoutePaths.orders),
  _NavTarget('Chat', RoutePaths.chat),
  _NavTarget('How It Works', RoutePaths.howItWorks),
];

/// Desktop & tablet web layout featuring top navigation bar, clean spacing,
/// theme toggle, and account controls.
class WebLayout extends ConsumerWidget {
  const WebLayout({
    super.key,
    required this.currentLocation,
    required this.child,
  });

  final String currentLocation;
  final Widget child;

  bool _isActive(String path) {
    if (path == RoutePaths.home) return currentLocation == '/';
    return currentLocation == path || currentLocation.startsWith('$path/');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final showFullNav = width >= 1180;
    final themeMode = ref.watch(themeModeProvider);
    final isDark = themeMode == ThemeMode.dark;
    final authProfile = ref.watch(authenticatedProfileProvider);
    final isAdmin = ref.watch(isAdminAuthorizedProvider);

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(68),
        child: Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(
              bottom: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppConstants.maxContentWidth,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => context.go(RoutePaths.home),
                        borderRadius: AppSpacing.borderRadiusSm,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          child: AppLogo(size: 34),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final item in _primaryNav)
                                _TopNavLink(
                                  label: item.label,
                                  isSelected: _isActive(item.path),
                                  onTap: () => context.go(item.path),
                                ),
                              if (showFullNav) ...[
                                _TopNavLink(
                                  label: 'Rentals',
                                  isSelected: _isActive(RoutePaths.rentals),
                                  onTap: () => context.go(RoutePaths.rentals),
                                ),
                                _TopNavLink(
                                  label: 'Orders',
                                  isSelected: _isActive(RoutePaths.orders),
                                  onTap: () => context.go(RoutePaths.orders),
                                ),
                                _TopNavLink(
                                  label: 'How It Works',
                                  isSelected: _isActive(RoutePaths.howItWorks),
                                  onTap: () =>
                                      context.go(RoutePaths.howItWorks),
                                ),
                              ] else
                                PopupMenuButton<String>(
                                  tooltip: 'More pages',
                                  onSelected: (path) => context.go(path),
                                  itemBuilder: (context) => [
                                    for (final item in _secondaryNav)
                                      PopupMenuItem(
                                        value: item.path,
                                        child: Text(item.label),
                                      ),
                                  ],
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'More',
                                          style: theme.textTheme.labelLarge,
                                        ),
                                        const SizedBox(width: 2),
                                        const Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      IconButton(
                        tooltip: 'Messages',
                        onPressed: () => context.go(RoutePaths.chat),
                        icon: Icon(
                          _isActive(RoutePaths.chat)
                              ? Icons.chat_bubble_rounded
                              : Icons.chat_bubble_outline_rounded,
                          size: 20,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Profile',
                        onPressed: () => context.go(RoutePaths.profile),
                        icon: Icon(
                          _isActive(RoutePaths.profile)
                              ? Icons.person_rounded
                              : Icons.person_outline_rounded,
                          size: 21,
                        ),
                      ),
                      IconButton(
                        tooltip: isDark ? 'Light mode' : 'Dark mode',
                        onPressed: () =>
                            ref.read(themeModeProvider.notifier).toggle(),
                        icon: Icon(
                          isDark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (isAdmin) ...[
                        AppButton(
                          label: 'Admin',
                          variant: AppButtonVariant.outline,
                          compact: true,
                          onPressed: () => context.go(RoutePaths.admin),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (authProfile != null) ...[
                        PopupMenuButton<String>(
                          tooltip: authProfile.fullName,
                          onSelected: (action) async {
                            if (action == 'profile') {
                              context.go(RoutePaths.profile);
                            } else if (action == 'admin') {
                              context.go(RoutePaths.admin);
                            } else if (action == 'logout') {
                              await ref
                                  .read(authStateProvider.notifier)
                                  .signOut();
                              if (context.mounted) {
                                context.go(RoutePaths.home);
                              }
                            }
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'profile',
                              child: Text(
                                '${authProfile.fullName} (${authProfile.role.label})',
                              ),
                            ),
                            if (isAdmin)
                              const PopupMenuItem(
                                value: 'admin',
                                child: Text('Super Admin Panel'),
                              ),
                            const PopupMenuItem(
                              value: 'logout',
                              child: Text('Sign out'),
                            ),
                          ],
                          child: Chip(
                            avatar: CircleAvatar(
                              backgroundColor: AppColors.primaryNavy,
                              child: Text(
                                authProfile.fullName.trim().isNotEmpty
                                    ? authProfile.fullName
                                          .trim()
                                          .characters
                                          .first
                                          .toUpperCase()
                                    : 'S',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.constructionYellow,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            label: Text(
                              authProfile.role.label,
                              style: theme.textTheme.labelMedium,
                            ),
                          ),
                        ),
                      ] else ...[
                        AppButton(
                          label: 'Sign in',
                          variant: AppButtonVariant.ghost,
                          compact: true,
                          onPressed: () => context.push(RoutePaths.login),
                        ),
                        const SizedBox(width: 6),
                        AppButton(
                          label: 'Register',
                          variant: AppButtonVariant.accent,
                          compact: true,
                          onPressed: () => context.push(RoutePaths.register),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      body: child,
    );
  }
}

class _TopNavLink extends StatelessWidget {
  const _TopNavLink({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: isSelected
              ? (isDark ? AppColors.darkSurfaceVariant : AppColors.yellowSoft)
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          minimumSize: const Size(0, 38),
          shape: const RoundedRectangleBorder(
            borderRadius: AppSpacing.borderRadiusSm,
          ),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? (isDark
                      ? AppColors.constructionYellow
                      : AppColors.primaryNavy)
                : theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
