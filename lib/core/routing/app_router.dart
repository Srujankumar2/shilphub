import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/widgets/error_state_view.dart';
import 'package:shilphub/features/admin/presentation/screens/admin_access_denied_screen.dart';
import 'package:shilphub/features/admin/presentation/screens/admin_dashboard_screen.dart';
import 'package:shilphub/features/auth/presentation/screens/login_screen.dart';
import 'package:shilphub/features/auth/presentation/screens/register_screen.dart';
import 'package:shilphub/features/chat/presentation/screens/chat_screen.dart';
import 'package:shilphub/features/download/presentation/screens/download_screen.dart';
import 'package:shilphub/features/equipment/presentation/screens/equipment_detail_screen.dart';
import 'package:shilphub/features/equipment/presentation/screens/equipment_screen.dart';
import 'package:shilphub/features/equipment/presentation/screens/post_equipment_screen.dart';
import 'package:shilphub/features/home/presentation/screens/home_screen.dart';
import 'package:shilphub/features/how_it_works/presentation/screens/how_it_works_screen.dart';
import 'package:shilphub/features/jobs/presentation/screens/job_detail_screen.dart';
import 'package:shilphub/features/jobs/presentation/screens/jobs_screen.dart';
import 'package:shilphub/features/jobs/presentation/screens/post_job_screen.dart';
import 'package:shilphub/features/marketplace/presentation/screens/marketplace_screen.dart';
import 'package:shilphub/features/materials/presentation/screens/material_detail_screen.dart';
import 'package:shilphub/features/materials/presentation/screens/materials_screen.dart';
import 'package:shilphub/features/materials/presentation/screens/post_material_screen.dart';
import 'package:shilphub/features/orders/presentation/screens/orders_screen.dart';
import 'package:shilphub/features/profile/presentation/screens/profile_screen.dart';
import 'package:shilphub/features/rentals/presentation/screens/rentals_screen.dart';
import 'package:shilphub/features/suppliers/presentation/screens/supplier_detail_screen.dart';
import 'package:shilphub/features/suppliers/presentation/screens/suppliers_screen.dart';
import 'package:shilphub/features/workers/presentation/screens/worker_detail_screen.dart';
import 'package:shilphub/features/workers/presentation/screens/workers_screen.dart';
import 'package:shilphub/layouts/adaptive_layout.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';

class _RouterRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

/// Shared declarative router supporting deep linking on Web and Android.
final appRouterProvider = Provider<GoRouter>((ref) {
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  final shellNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'shell');
  final refreshNotifier = _RouterRefreshNotifier();

  ref.listen<bool>(isAdminAuthorizedProvider, (_, _) {
    refreshNotifier.refresh();
  });
  ref.listen<AppAuthState>(authStateProvider, (prev, next) {
    if (prev?.status != next.status || prev?.profile?.id != next.profile?.id) {
      refreshNotifier.refresh();
    }
  });
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: RoutePaths.home,
    debugLogDiagnostics: false,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final path = state.uri.path;
      final isAdminPath =
          path == RoutePaths.admin || path.startsWith('/admin/');
      final isLive = ref.read(isLiveMarketplaceProvider);
      final authState = ref.read(authStateProvider);
      final isAdminAuthorized = ref.read(isAdminAuthorizedProvider);

      if (isAdminPath && path != RoutePaths.adminAccessDenied) {
        // Hold on the loading gate while live auth + profiles + user_roles are
        // still hydrating so legitimate Super Admins are never bounced to
        // /admin/access-denied on cold load or hard refresh.
        if (isLive && authState.isLoading) {
          return null;
        }
        if (!isAdminAuthorized) {
          return RoutePaths.adminAccessDenied;
        }
      }

      // Enforce live role-based authorization on direct posting routes.
      if (isLive) {
        final user = ref.read(authenticatedProfileProvider);
        final isActive = user != null && user.isActive;
        final isAdmin = isActive && user.isActiveSuperAdmin;

        if (path == RoutePaths.postMaterial &&
            !(isAdmin || (isActive && user.hasRole(UserRole.supplier)))) {
          return RoutePaths.materials;
        }
        if (path == RoutePaths.postEquipment &&
            !(isAdmin || (isActive && user.hasRole(UserRole.equipmentOwner)))) {
          return RoutePaths.equipment;
        }
        if (path == RoutePaths.postJob &&
            !(isAdmin || (isActive && user.hasRole(UserRole.contractor)))) {
          return RoutePaths.jobs;
        }
      }
      return null;
    },
    routes: [
      ShellRoute(
        navigatorKey: shellNavigatorKey,
        builder: (context, state, child) =>
            AdaptiveLayout(currentLocation: state.uri.path, child: child),
        routes: [
          GoRoute(
            path: RoutePaths.home,
            name: RouteNames.home,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: HomeScreen()),
          ),
          GoRoute(
            path: RoutePaths.marketplace,
            name: RouteNames.marketplace,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: MarketplaceScreen()),
          ),
          GoRoute(
            path: RoutePaths.workers,
            name: RouteNames.workers,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: WorkersScreen()),
          ),
          GoRoute(
            path: RoutePaths.workerDetails,
            name: RouteNames.workerDetails,
            pageBuilder: (context, state) => NoTransitionPage(
              child: WorkerDetailScreen(
                workerId: state.pathParameters['id'] ?? '',
              ),
            ),
          ),
          GoRoute(
            path: RoutePaths.jobs,
            name: RouteNames.jobs,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: JobsScreen()),
          ),
          GoRoute(
            path: RoutePaths.postJob,
            name: RouteNames.postJob,
            pageBuilder: (context, state) => NoTransitionPage(
              child: PostJobScreen(
                editJobId: state.uri.queryParameters['edit'],
              ),
            ),
          ),
          GoRoute(
            path: RoutePaths.jobDetails,
            name: RouteNames.jobDetails,
            pageBuilder: (context, state) => NoTransitionPage(
              child: JobDetailScreen(jobId: state.pathParameters['id'] ?? ''),
            ),
          ),
          GoRoute(
            path: RoutePaths.materials,
            name: RouteNames.materials,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: MaterialsScreen()),
          ),
          GoRoute(
            path: RoutePaths.postMaterial,
            name: RouteNames.postMaterial,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: PostMaterialScreen()),
          ),
          GoRoute(
            path: RoutePaths.materialDetails,
            name: RouteNames.materialDetails,
            pageBuilder: (context, state) => NoTransitionPage(
              child: MaterialDetailScreen(
                materialId: state.pathParameters['id'] ?? '',
              ),
            ),
          ),
          GoRoute(
            path: RoutePaths.suppliers,
            name: RouteNames.suppliers,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: SuppliersScreen()),
          ),
          GoRoute(
            path: RoutePaths.supplierDetails,
            name: RouteNames.supplierDetails,
            pageBuilder: (context, state) => NoTransitionPage(
              child: SupplierDetailScreen(
                supplierId: state.pathParameters['id'] ?? '',
              ),
            ),
          ),
          GoRoute(
            path: RoutePaths.equipment,
            name: RouteNames.equipment,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: EquipmentScreen()),
          ),
          GoRoute(
            path: RoutePaths.postEquipment,
            name: RouteNames.postEquipment,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: PostEquipmentScreen()),
          ),
          GoRoute(
            path: RoutePaths.equipmentDetails,
            name: RouteNames.equipmentDetails,
            pageBuilder: (context, state) => NoTransitionPage(
              child: EquipmentDetailScreen(
                equipmentId: state.pathParameters['id'] ?? '',
              ),
            ),
          ),
          GoRoute(
            path: RoutePaths.rentals,
            name: RouteNames.rentals,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: RentalsScreen()),
          ),
          GoRoute(
            path: RoutePaths.orders,
            name: RouteNames.orders,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: OrdersScreen()),
          ),
          GoRoute(
            path: RoutePaths.chat,
            name: RouteNames.chat,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: ChatScreen()),
          ),
          GoRoute(
            path: RoutePaths.profile,
            name: RouteNames.profile,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: ProfileScreen()),
          ),
          GoRoute(
            path: RoutePaths.howItWorks,
            name: RouteNames.howItWorks,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: HowItWorksScreen()),
          ),
          GoRoute(
            path: RoutePaths.download,
            name: RouteNames.download,
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: DownloadScreen()),
          ),
        ],
      ),
      GoRoute(
        path: RoutePaths.login,
        name: RouteNames.login,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: RoutePaths.register,
        name: RouteNames.register,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: RoutePaths.adminAccessDenied,
        name: RouteNames.adminAccessDenied,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const AdminAccessDeniedScreen(),
      ),
      GoRoute(
        path: RoutePaths.admin,
        name: RouteNames.admin,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const _AdminAuthGate(child: AdminDashboardScreen()),
      ),
      GoRoute(
        path: RoutePaths.adminSectionPattern,
        name: RouteNames.adminSection,
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => _AdminAuthGate(
          child: AdminDashboardScreen(
            sectionSlug: state.pathParameters['section'],
          ),
        ),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: ErrorStateView(
        title: 'Page not found',
        message: 'We could not find "${state.uri.path}".',
        actionLabel: 'Back to Home',
        onAction: () => context.go(RoutePaths.home),
      ),
    ),
  );
});

/// Keeps protected Super Admin content strictly hidden while live auth/roles
/// initialize or when authorization is absent.
class _AdminAuthGate extends ConsumerWidget {
  const _AdminAuthGate({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLive = ref.watch(isLiveMarketplaceProvider);
    final authState = ref.watch(authStateProvider);
    final isAuthorized = ref.watch(isAdminAuthorizedProvider);

    if (isLive && authState.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!isAuthorized) {
      return const AdminAccessDeniedScreen();
    }
    return child;
  }
}
