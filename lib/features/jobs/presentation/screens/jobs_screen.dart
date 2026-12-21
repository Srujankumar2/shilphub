import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/responsive/breakpoints.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/formatters.dart';
import 'package:shilphub/core/utils/geo_utils.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_footer.dart';
import 'package:shilphub/core/widgets/distance_filter_bar.dart';
import 'package:shilphub/core/widgets/empty_state_view.dart';
import 'package:shilphub/core/widgets/error_state_view.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/models/job_model.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';
import 'package:shilphub/services/explainable_ai_services.dart';

class JobsScreen extends ConsumerStatefulWidget {
  const JobsScreen({super.key});

  @override
  ConsumerState<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends ConsumerState<JobsScreen> {
  String _query = '';
  String? _selectedSkill;
  JobStatus? _selectedStatus;
  bool _myJobsOnly = false;
  bool _showMyApplications = false;
  double? _maxDistanceKm;
  bool _sortByNearest = false;
  Future<List<JobModel>>? _nearbyFuture;
  String _lastNearbyKey = '';

  void _refreshNearbyIfNeeded({
    required double? lat,
    required double? lng,
    required double? radiusKm,
    required String? skill,
    required bool isLive,
  }) {
    if (!isLive || lat == null || lng == null || radiusKm == null) {
      _nearbyFuture = null;
      _lastNearbyKey = '';
      return;
    }
    final key = '$lat:$lng:$radiusKm:${skill ?? ''}';
    if (key != _lastNearbyKey) {
      _lastNearbyKey = key;
      _nearbyFuture = ref
          .read(jobRepositoryProvider)
          .getJobs(
            nearLat: lat,
            nearLng: lng,
            maxRadiusKm: radiusKm,
            skill: skill,
          );
    }
  }

  StatusBadgeTone _appTone(ApplicationStatus s) => switch (s) {
    ApplicationStatus.pending => StatusBadgeTone.warning,
    ApplicationStatus.shortlisted => StatusBadgeTone.info,
    ApplicationStatus.accepted => StatusBadgeTone.success,
    ApplicationStatus.rejected => StatusBadgeTone.error,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isMobile = Breakpoints.isMobile(context);
    final isLive = ref.watch(isWorkersJobsLiveProvider);
    final authProfile = ref.watch(authenticatedProfileProvider);
    final isContractor =
        authProfile != null &&
        authProfile.hasRole(UserRole.contractor) &&
        authProfile.isActive;
    final isWorker =
        authProfile != null &&
        authProfile.hasRole(UserRole.worker) &&
        authProfile.isActive;
    final activeLocation = ref.watch(activeLocationProvider);

    final useServerNearby =
        !_showMyApplications &&
        !_myJobsOnly &&
        isLive &&
        activeLocation?.hasValidCoordinates == true &&
        _maxDistanceKm != null;
    _refreshNearbyIfNeeded(
      lat: activeLocation?.latitude,
      lng: activeLocation?.longitude,
      radiusKm: _maxDistanceKm,
      skill: _selectedSkill,
      isLive: isLive,
    );

    final jobsAsync = ref.watch(jobsProvider);

    return SingleChildScrollView(
      child: Column(
        children: [
          ContentContainer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.sm,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Jobs', style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 4),
                        Text(
                          'Browse active construction requirements and manage applications.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        if (isLive && isWorker)
                          FilterChip(
                            label: const Text('My Applications'),
                            selected: _showMyApplications,
                            onSelected: (v) =>
                                setState(() => _showMyApplications = v),
                          ),
                        if (isLive && isContractor)
                          FilterChip(
                            label: const Text('My Posted Jobs'),
                            selected: _myJobsOnly,
                            onSelected: (v) => setState(() {
                              _myJobsOnly = v;
                              if (v) _showMyApplications = false;
                            }),
                          ),
                        if (!isLive ||
                            isContractor ||
                            (authProfile?.isActiveSuperAdmin ?? false))
                          AppButton(
                            label: 'Post Job',
                            variant: AppButtonVariant.accent,
                            icon: Icons.add_rounded,
                            onPressed: () => context.go(RoutePaths.postJob),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (!isLive) ...[
                  const DemoDataBanner(),
                  const SizedBox(height: AppSpacing.sm),
                ],
                const AiFeatureNotice(
                  icon: Icons.handshake_outlined,
                  title: 'AI Worker–Job Matching (Rule-Based)',
                  description: 'Ranks workers and open jobs by explainable weights: skills (40 pts), availability (15 pts), experience (15 pts), approximate proximity (15 pts), and wage alignment (15 pts). Not a trained ML model.',
                ),
                const SizedBox(height: AppSpacing.md),
                if (isWorker && !_showMyApplications && !_myJobsOnly) ...[
                  _RecommendedJobsPanel(jobsAsync: jobsAsync),
                  const SizedBox(height: AppSpacing.md),
                ],
                if (_showMyApplications && isLive && isWorker)
                  _buildMyApplications(context)
                else ...[
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      SizedBox(
                        width: isMobile ? double.infinity : 300,
                        child: SearchInput(
                          hintText: 'Search job title, contractor, or city…',
                          onChanged: (v) => setState(() => _query = v),
                        ),
                      ),
                      SizedBox(
                        width: isMobile ? double.infinity : 200,
                        child: DropdownButtonFormField<String?>(
                          initialValue: _selectedSkill,
                          isDense: true,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Required Skill',
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('All skills'),
                            ),
                            for (final skill in AppConstants.workerSkills)
                              DropdownMenuItem(
                                value: skill,
                                child: Text(skill),
                              ),
                          ],
                          onChanged: (v) => setState(() => _selectedSkill = v),
                        ),
                      ),
                      SizedBox(
                        width: isMobile ? double.infinity : 170,
                        child: DropdownButtonFormField<JobStatus?>(
                          initialValue: _selectedStatus,
                          isDense: true,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Status',
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text('All statuses'),
                            ),
                            for (final st in JobStatus.values)
                              DropdownMenuItem(
                                value: st,
                                child: Text(st.label),
                              ),
                          ],
                          onChanged: (v) => setState(() => _selectedStatus = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  DistanceFilterBar(
                    maxDistanceKm: _maxDistanceKm,
                    sortByNearest: _sortByNearest,
                    onMaxDistanceChanged: (v) =>
                        setState(() => _maxDistanceKm = v),
                    onSortByNearestChanged: (v) =>
                        setState(() => _sortByNearest = v),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (useServerNearby)
                    FutureBuilder<List<JobModel>>(
                      future: _nearbyFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const LoadingSkeleton(height: 220);
                        }
                        if (snapshot.hasError) {
                          return ErrorStateView(
                            title: 'Could not load nearby jobs',
                            message: '${snapshot.error}',
                            actionLabel: 'Retry',
                            onAction: () => setState(() => _lastNearbyKey = ''),
                          );
                        }
                        return _buildJobsGrid(
                          context,
                          snapshot.data ?? const [],
                          activeLocation: activeLocation,
                          authUserId: authProfile?.id,
                        );
                      },
                    )
                  else
                    jobsAsync.when(
                      loading: () => const LoadingSkeleton(height: 220),
                      error: (e, _) => ErrorStateView(
                        title: 'Could not load jobs',
                        message: '$e',
                        actionLabel: 'Retry',
                        onAction: () => ref.invalidate(jobsProvider),
                      ),
                      data: (jobs) => _buildJobsGrid(
                        context,
                        jobs,
                        activeLocation: activeLocation,
                        authUserId: authProfile?.id,
                      ),
                    ),
                ],
              ],
            ),
          ),
          if (!isMobile) const AppFooter(),
        ],
      ),
    );
  }

  Widget _buildMyApplications(BuildContext context) {
    final theme = Theme.of(context);
    final appsAsync = ref.watch(myJobApplicationsProvider);

    return appsAsync.when(
      loading: () => const LoadingSkeleton(height: 180),
      error: (e, _) => ErrorStateView(
        title: 'Could not load your applications',
        message: '$e',
        actionLabel: 'Retry',
        onAction: () => ref.invalidate(myJobApplicationsProvider),
      ),
      data: (apps) {
        if (apps.isEmpty) {
          return const EmptyStateView(
            icon: Icons.assignment_outlined,
            title: 'No applications yet',
            description: 'Open any job listing and apply with your worker profile to track status here.',
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final app in apps) ...[
              AppCard(
                onTap: () => context.go(RoutePaths.jobDetail(app.jobId)),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            app.jobTitle ?? 'Job Posting',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          InfoRow(
                            icon: Icons.location_on_outlined,
                            label: app.jobLocation ?? 'See job details',
                          ),
                          if (app.coverNote.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              app.coverNote,
                              style: theme.textTheme.bodySmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          const SizedBox(height: 6),
                          Text(
                            'Applied ${Formatters.date(app.createdAt)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    StatusBadge(
                      label: app.status.label,
                      tone: _appTone(app.status),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
        );
      },
    );
  }

  Widget _buildJobsGrid(
    BuildContext context,
    List<JobModel> jobs, {
    required SavedAddressModel? activeLocation,
    required String? authUserId,
  }) {
    final theme = Theme.of(context);

    double? distOf(JobModel j) {
      if (j.distanceKm != null) return j.distanceKm;
      if (activeLocation != null && activeLocation.hasValidCoordinates) {
        return GeoUtils.haversineDistanceKm(
          lat1: activeLocation.latitude,
          lng1: activeLocation.longitude,
          lat2: j.latitude,
          lng2: j.longitude,
        );
      }
      return null;
    }

    final filtered = jobs.where((j) {
      if (_myJobsOnly && j.contractorId != authUserId) return false;
      if (_selectedStatus != null && j.status != _selectedStatus) return false;
      if (_selectedSkill != null &&
          !j.requiredSkills.contains(_selectedSkill)) {
        return false;
      }
      if (_maxDistanceKm != null) {
        final d = distOf(j);
        if (d == null || d > _maxDistanceKm!) return false;
      }
      final q = _query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return '${j.title} ${j.location} ${j.contractorName} ${j.requiredSkills.join(' ')}'
          .toLowerCase()
          .contains(q);
    }).toList();

    if (_sortByNearest &&
        activeLocation != null &&
        activeLocation.hasValidCoordinates) {
      filtered.sort((a, b) {
        final da = distOf(a) ?? double.infinity;
        final db = distOf(b) ?? double.infinity;
        return da.compareTo(db);
      });
    }

    if (filtered.isEmpty) {
      return const EmptyStateView(
        icon: Icons.work_outline_rounded,
        title: 'No matching jobs',
        description: 'No jobs match your current filters yet. Try clearing filters or posting a job.',
      );
    }

    return ResponsiveCardGrid(
      minDesktopColumns: 2,
      children: [
        for (final job in filtered)
          AppCard(
            onTap: () => context.go(RoutePaths.jobDetail(job.id)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        job.title,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(
                      label: job.status.label,
                      tone: switch (job.status) {
                        JobStatus.open => StatusBadgeTone.success,
                        JobStatus.inProgress => StatusBadgeTone.info,
                        JobStatus.closed => StatusBadgeTone.neutral,
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        job.contractorName,
                        style: theme.textTheme.bodySmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (job.contractorVerified) ...[
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.verified_rounded,
                        size: 14,
                        color: AppColors.success,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  job.description,
                  style: theme.textTheme.bodyMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final skill in job.requiredSkills)
                      StatusBadge(label: skill, tone: StatusBadgeTone.neutral),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: 6,
                  children: [
                    InfoRow(
                      icon: Icons.payments_outlined,
                      label:
                          '${Formatters.currency(job.salary)}/${job.salaryUnit}',
                    ),
                    InfoRow(
                      icon: Icons.groups_outlined,
                      label: '${job.workersRequired} workers',
                    ),
                    InfoRow(icon: Icons.schedule_rounded, label: job.duration),
                    InfoRow(
                      icon: Icons.location_on_outlined,
                      label: [
                        job.location,
                        if (distOf(job) != null)
                          GeoUtils.formatDistance(
                            distOf(job),
                            isRoadDistance: false,
                          )!,
                      ].join(' · '),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _RecommendedJobsPanel extends ConsumerWidget {
  const _RecommendedJobsPanel({required this.jobsAsync});

  final AsyncValue<List<JobModel>> jobsAsync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final workerAsync = ref.watch(myWorkerProfileProvider);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_awesome_outlined,
                size: 20,
                color: AppColors.info,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Recommended Jobs for You (Rule-Based Score)',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Ranked using your worker profile against open jobs by skills, availability, experience, proximity, and wage alignment. Not a trained ML model.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          workerAsync.when(
            loading: () => const LoadingSkeleton(height: 90),
            error: (e, _) => ErrorStateView(
              title: 'Could not load your worker profile',
              message: '$e',
              actionLabel: 'Retry',
              onAction: () => ref.invalidate(myWorkerProfileProvider),
            ),
            data: (worker) {
              if (worker == null) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Complete your Worker Profile (skills, location, and expected wage) to receive personalized job recommendations.',
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    AppButton(
                      label: 'Set Up Worker Profile',
                      variant: AppButtonVariant.outline,
                      compact: true,
                      onPressed: () => context.go(RoutePaths.workers),
                    ),
                  ],
                );
              }

              return jobsAsync.when(
                loading: () => const LoadingSkeleton(height: 100),
                error: (e, _) => ErrorStateView(
                  title: 'Could not load job recommendations',
                  message: '$e',
                  actionLabel: 'Retry',
                  onAction: () => ref.invalidate(jobsProvider),
                ),
                data: (jobs) {
                  final openJobs = jobs
                      .where((j) => j.status == JobStatus.open && !j.isArchived)
                      .toList();
                  if (openJobs.isEmpty) {
                    return Text(
                      'No open jobs are available to recommend right now.',
                      style: theme.textTheme.bodyMedium,
                    );
                  }

                  final top = ExplainableRecommendationEngine.rankJobsForWorker(
                    worker: worker,
                    jobs: openJobs,
                  ).take(3).toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final match in top) ...[
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  match.item.title,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (match.item.contractorVerified) ...[
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.verified_rounded,
                                  size: 14,
                                  color: AppColors.success,
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            '${Formatters.currency(match.item.salary)}/${match.item.salaryUnit} · ${match.item.location}\n${match.reasons.join(' · ')}',
                          ),
                          isThreeLine: true,
                          trailing: StatusBadge(
                            label: '${match.score}/100',
                            tone: match.score >= 70
                                ? StatusBadgeTone.success
                                : match.score >= 45
                                ? StatusBadgeTone.info
                                : StatusBadgeTone.neutral,
                          ),
                          onTap: () =>
                              context.go(RoutePaths.jobDetail(match.item.id)),
                        ),
                      ],
                    ],
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
