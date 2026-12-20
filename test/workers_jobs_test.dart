import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/app.dart';
import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/routing/app_router.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/models/job_model.dart';
import 'package:shilphub/models/profile_model.dart';
import 'package:shilphub/models/worker_profile_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';
import 'package:shilphub/repositories/interfaces/marketplace_repositories.dart';

class _FakeWorkerRepo implements WorkerRepository {
  _FakeWorkerRepo();
  final List<WorkerProfileModel> items = const [];
  final WorkerProfileModel? myProfile = null;

  @override
  Future<List<WorkerProfileModel>> getWorkers({
    String? query,
    String? skill,
    bool? availableOnly,
    double? nearLat,
    double? nearLng,
    double? maxRadiusKm,
  }) async => items;

  @override
  Future<WorkerProfileModel?> getWorkerById(String id) async =>
      items.where((w) => w.id == id).firstOrNull;

  @override
  Future<WorkerProfileModel?> getMyWorkerProfile(String profileId) async =>
      myProfile;

  @override
  Future<WorkerProfileModel> createWorkerProfile(
    WorkerProfileModel worker,
  ) async => worker;

  @override
  Future<WorkerProfileModel> updateWorkerProfile(
    WorkerProfileModel worker,
  ) async => worker;
}

class _FakeJobRepo implements JobRepository {
  _FakeJobRepo({this.jobs = const [], this.apps = const []});
  final List<JobModel> jobs;
  final List<JobApplicationModel> apps;
  ApplicationStatus? lastUpdatedStatus;

  @override
  Future<List<JobModel>> getJobs({
    String? query,
    String? skill,
    JobStatus? status,
    double? nearLat,
    double? nearLng,
    double? maxRadiusKm,
  }) async => jobs;

  @override
  Future<JobModel?> getJobById(String id) async =>
      jobs.where((j) => j.id == id).firstOrNull;

  @override
  Future<List<JobModel>> getMyJobs(String contractorId) async =>
      jobs.where((j) => j.contractorId == contractorId).toList();

  @override
  Future<JobModel> createJob(JobModel job) async => job;

  @override
  Future<JobModel> updateJob(JobModel job) async => job;

  @override
  Future<void> archiveJob(String jobId) async {}

  @override
  Future<List<JobApplicationModel>> getApplicationsForJob(String jobId) async =>
      apps.where((a) => a.jobId == jobId).toList();

  @override
  Future<List<JobApplicationModel>> getMyApplications(
    String workerProfileId,
  ) async => apps.where((a) => a.workerId == workerProfileId).toList();

  @override
  Future<JobApplicationModel> applyToJob({
    required String jobId,
    required String workerId,
    required String coverNote,
  }) async => JobApplicationModel(
    id: 'app-new',
    jobId: jobId,
    workerId: workerId,
    workerName: 'Test Worker',
    coverNote: coverNote,
    status: ApplicationStatus.pending,
    createdAt: DateTime(2026, 12, 20),
  );

  @override
  Future<void> updateApplicationStatus({
    required String applicationId,
    required ApplicationStatus status,
  }) async {
    lastUpdatedStatus = status;
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('WorkerProfileModel maps safe columns and blocks protected writes', () {
    final w = WorkerProfileModel.fromSupabase(
      const {
        'id': 'wp-1',
        'profile_id': 'u-1',
        'skills': ['Masonry', 'Plastering'],
        'experience_years': 8,
        'expected_wage': 950,
        'wage_unit': 'day',
        'location': 'Pune',
        'service_radius_km': 40,
        'is_available': true,
        'approx_latitude': 18.52,
        'approx_longitude': 73.86,
        'rating': 4.7,
        'completed_jobs': 12,
      },
      publicProfile: const {
        'id': 'u-1',
        'full_name': 'Ramesh Kumar',
        'is_verified': true,
      },
      distanceKm: 6.4,
    );

    expect(w.fullName, 'Ramesh Kumar');
    expect(w.isVerified, isTrue);
    expect(w.phoneNumber, isEmpty);
    expect(w.distanceKm, 6.4);
    expect(w.serviceRadiusKm, 40);

    final insert = w.toInsertPayload();
    expect(insert.containsKey('rating'), isFalse);
    expect(insert.containsKey('completed_jobs'), isFalse);
    expect(insert.containsKey('geo_point'), isFalse);
    expect(insert.containsKey('approx_latitude'), isFalse);
    expect(insert['service_radius_km'], 40);
  });

  test('JobModel formats SQL start_date and preserves safe public fields', () {
    final job = JobModel.fromSupabase(
      const {
        'id': 'job-101',
        'contractor_id': 'c-1',
        'title': 'RCC Column Work',
        'description': 'Need 5 bar benders',
        'required_skills': ['Bar Bending'],
        'salary': 1100,
        'salary_unit': 'day',
        'location': 'Baner, Pune',
        'workers_required': 5,
        'start_date': '2027-01-15',
        'duration': '3 weeks',
        'status': 'open',
        'approx_latitude': 18.56,
        'approx_longitude': 73.79,
        'created_at': '2026-12-20T10:00:00Z',
      },
      publicProfile: const {
        'id': 'c-1',
        'full_name': 'Srujan',
        'company_name': 'Apex Builders',
        'is_verified': true,
      },
    );

    expect(job.contractorName, 'Apex Builders');
    expect(job.contractorVerified, isTrue);
    expect(job.toInsertPayload()['start_date'], '2027-01-15');
    expect(job.toUpdatePayload().containsKey('contractor_id'), isFalse);
    expect(job.toUpdatePayload().containsKey('geo_point'), isFalse);
  });

  testWidgets(
    'Live WorkersScreen shows Create Worker Profile for worker role',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const workerUser = ProfileModel(
        id: 'u-w1',
        fullName: 'Vikram Worker',
        email: 'v@example.com',
        phoneNumber: '9876543210',
        location: 'Pune',
        role: UserRole.worker,
        roles: [UserRole.worker],
      );

      final container = ProviderContainer(
        overrides: [
          isWorkersJobsLiveProvider.overrideWithValue(true),
          authenticatedProfileProvider.overrideWithValue(workerUser),
          workerRepositoryProvider.overrideWithValue(_FakeWorkerRepo()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ShilpHubApp(),
        ),
      );
      await tester.pumpAndSettle();

      container.read(appRouterProvider).go(RoutePaths.workers);
      await tester.pumpAndSettle();

      expect(find.text('Create Worker Profile'), findsOneWidget);
      expect(find.text('No matching workers'), findsOneWidget);
    },
  );

  testWidgets(
    'Contractor job owner sees applicants with Shortlist/Accept/Reject',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const contractorUser = ProfileModel(
        id: 'c-1',
        fullName: 'Srujan Contractor',
        email: 'c@example.com',
        phoneNumber: '9876543210',
        location: 'Pune',
        role: UserRole.contractor,
        roles: [UserRole.contractor],
      );

      final sampleJob = JobModel(
        id: 'job-live-1',
        contractorId: 'c-1',
        contractorName: 'Srujan Contractor',
        title: 'Brick Masonry Team',
        description: 'Second floor masonry work',
        requiredSkills: const ['Masonry'],
        salary: 950,
        salaryUnit: 'day',
        location: 'Kothrud, Pune',
        workersRequired: 4,
        startDate: DateTime(2027, 1, 20),
        duration: '2 weeks',
        status: JobStatus.open,
        createdAt: DateTime(2026, 12, 20),
      );

      final sampleApp = JobApplicationModel(
        id: 'app-1',
        jobId: 'job-live-1',
        workerId: 'wp-1',
        workerName: 'Ramesh Mason',
        coverNote: 'Available immediately with 3 helpers.',
        status: ApplicationStatus.pending,
        createdAt: DateTime(2026, 12, 20),
        workerSkills: const ['Masonry'],
        workerExperienceYears: 7,
      );

      final fakeRepo = _FakeJobRepo(jobs: [sampleJob], apps: [sampleApp]);

      final container = ProviderContainer(
        overrides: [
          isWorkersJobsLiveProvider.overrideWithValue(true),
          authenticatedProfileProvider.overrideWithValue(contractorUser),
          jobRepositoryProvider.overrideWithValue(fakeRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ShilpHubApp(),
        ),
      );
      await tester.pumpAndSettle();

      container.read(appRouterProvider).go(RoutePaths.jobDetail('job-live-1'));
      await tester.pumpAndSettle();

      expect(find.text('Brick Masonry Team'), findsOneWidget);
      expect(find.text('Ramesh Mason'), findsOneWidget);
      expect(find.text('Shortlist'), findsOneWidget);
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('Reject'), findsOneWidget);

      await tester.ensureVisible(find.text('Accept'));
      await tester.tap(find.text('Accept'));
      await tester.pumpAndSettle();
      expect(fakeRepo.lastUpdatedStatus, ApplicationStatus.accepted);
    },
  );
}
