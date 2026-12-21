import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/app.dart';
import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/routing/app_router.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/models/job_model.dart';
import 'package:shilphub/models/material_model.dart';
import 'package:shilphub/models/profile_model.dart';
import 'package:shilphub/models/worker_profile_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const workerUser = ProfileModel(
    id: 'u-worker',
    fullName: 'Ravi Mason',
    email: 'worker@example.com',
    phoneNumber: '',
    location: 'Pune',
    role: UserRole.worker,
    roles: [UserRole.worker],
  );

  const workerProfile = WorkerProfileModel(
    id: 'wp-1',
    profileId: 'u-worker',
    fullName: 'Ravi Mason',
    skills: ['Masonry'],
    experienceYears: 6,
    expectedWage: 900,
    wageUnit: 'day',
    location: 'Pune',
    isAvailable: true,
    phoneNumber: '',
    latitude: 18.52,
    longitude: 73.85,
  );

  testWidgets('JobsScreen shows recommended open jobs for active worker', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final openMatch = JobModel(
      id: 'j-match',
      contractorId: 'c1',
      contractorName: 'BuildPro',
      contractorVerified: true,
      title: 'RCC Slab Masonry',
      description: 'Need experienced mason',
      requiredSkills: const ['Masonry'],
      salary: 1000,
      salaryUnit: 'day',
      location: 'Pune',
      workersRequired: 2,
      startDate: DateTime(2027, 1, 10),
      duration: '2 weeks',
      status: JobStatus.open,
      createdAt: DateTime(2026, 12, 20),
      latitude: 18.53,
      longitude: 73.85,
    );
    final closedJob = JobModel(
      id: 'j-closed',
      contractorId: 'c2',
      contractorName: 'OldBuild',
      title: 'Closed Masonry Task',
      description: 'Already closed',
      requiredSkills: const ['Masonry'],
      salary: 1200,
      salaryUnit: 'day',
      location: 'Pune',
      workersRequired: 1,
      startDate: DateTime(2026, 11, 1),
      duration: '1 week',
      status: JobStatus.closed,
      createdAt: DateTime(2026, 10, 15),
    );

    final container = ProviderContainer(
      overrides: [
        isWorkersJobsLiveProvider.overrideWithValue(true),
        authenticatedProfileProvider.overrideWithValue(workerUser),
        myWorkerProfileProvider.overrideWith((ref) async => workerProfile),
        jobsProvider.overrideWith((ref) async => [openMatch, closedJob]),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ShilpHubApp(),
      ),
    );
    container.read(appRouterProvider).go(RoutePaths.jobs);
    await tester.pumpAndSettle();

    expect(
      find.text('Recommended Jobs for You (Rule-Based Score)'),
      findsOneWidget,
    );
    expect(find.text('RCC Slab Masonry'), findsWidgets);
    expect(find.textContaining('matching skill(s)'), findsOneWidget);
    expect(find.textContaining('/100'), findsWidgets);
    expect(find.text('Closed Masonry Task'), findsOneWidget);
  });

  testWidgets('JobsScreen prompts worker when profile is missing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final container = ProviderContainer(
      overrides: [
        isWorkersJobsLiveProvider.overrideWithValue(true),
        authenticatedProfileProvider.overrideWithValue(workerUser),
        myWorkerProfileProvider.overrideWith((ref) async => null),
        jobsProvider.overrideWith((ref) async => const []),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ShilpHubApp(),
      ),
    );
    container.read(appRouterProvider).go(RoutePaths.jobs);
    await tester.pumpAndSettle();

    expect(
      find.text('Recommended Jobs for You (Rule-Based Score)'),
      findsOneWidget,
    );
    expect(find.text('Set Up Worker Profile'), findsOneWidget);
  });

  testWidgets(
    'MaterialDetailScreen shows out-of-stock alternatives from distinct suppliers',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1200);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const target = MaterialModel(
        id: 'm-target',
        supplierId: 's1',
        supplierName: 'Supplier One',
        supplierPhone: '',
        name: 'OPC 53 Cement',
        category: 'Cement & Concrete',
        description: 'Currently unavailable',
        price: 410,
        unit: 'bag',
        quantity: 0,
        location: 'Pune',
      );
      const otherSupAlt = MaterialModel(
        id: 'm-alt',
        supplierId: 's2',
        supplierName: 'Verified Traders',
        supplierVerified: true,
        supplierPhone: '',
        name: 'OPC 43 Cement',
        category: 'Cement & Concrete',
        description: 'In stock alternative',
        price: 390,
        unit: 'bag',
        quantity: 80,
        location: 'Pune',
      );
      const outOfStockAlt = MaterialModel(
        id: 'm-oos',
        supplierId: 's3',
        supplierName: 'Empty Depot',
        supplierPhone: '',
        name: 'Zero Stock Cement',
        category: 'Cement & Concrete',
        description: 'Unavailable',
        price: 350,
        unit: 'bag',
        quantity: 0,
        location: 'Pune',
      );

      final container = ProviderContainer(
        overrides: [
          isLiveMarketplaceProvider.overrideWithValue(true),
          materialsProvider.overrideWith(
            (ref) async => const [target, otherSupAlt, outOfStockAlt],
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ShilpHubApp(),
        ),
      );
      container.read(appRouterProvider).go(RoutePaths.materialDetail('m-target'));
      await tester.pumpAndSettle();

      expect(
        find.text('Alternative Materials & Suppliers (Rule-Based)'),
        findsOneWidget,
      );
      expect(
        find.textContaining('currently out of stock'),
        findsOneWidget,
      );
      expect(find.textContaining('OPC 43 Cement'), findsOneWidget);
      expect(find.textContaining('Verified supplier'), findsOneWidget);
      expect(find.textContaining('Zero Stock Cement'), findsNothing);
    },
  );
}
