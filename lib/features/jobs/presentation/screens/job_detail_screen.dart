import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/formatters.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_text_field.dart';
import 'package:shilphub/core/widgets/empty_state_view.dart';
import 'package:shilphub/core/widgets/error_state_view.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/models/job_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';
import 'package:shilphub/services/explainable_ai_services.dart';

class JobDetailScreen extends ConsumerStatefulWidget {
  const JobDetailScreen({super.key, required this.jobId});

  final String jobId;

  @override
  ConsumerState<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends ConsumerState<JobDetailScreen> {
  bool _busy = false;

  StatusBadgeTone _appTone(ApplicationStatus s) => switch (s) {
    ApplicationStatus.pending => StatusBadgeTone.warning,
    ApplicationStatus.shortlisted => StatusBadgeTone.info,
    ApplicationStatus.accepted => StatusBadgeTone.success,
    ApplicationStatus.rejected => StatusBadgeTone.error,
  };

  Future<void> _apply(JobModel job) async {
    final myWp = await ref.read(myWorkerProfileProvider.future);
    if (!mounted) return;
    if (myWp == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Create your Worker Profile on the Workers page before applying.',
          ),
        ),
      );
      context.go(RoutePaths.workers);
      return;
    }

    final noteCtrl = TextEditingController();
    final submittedNote = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Apply to "${job.title}"'),
        content: SizedBox(
          width: 440,
          child: AppTextField(
            controller: noteCtrl,
            label: 'Cover Note (optional)',
            hintText: 'Share relevant experience, availability, or team size.',
            maxLines: 3,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(noteCtrl.text.trim()),
            child: const Text('Submit Application'),
          ),
        ],
      ),
    );
    noteCtrl.dispose();
    if (submittedNote == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(jobRepositoryProvider)
          .applyToJob(
            jobId: job.id,
            workerId: myWp.id,
            coverNote: submittedNote,
          );
      ref.invalidate(myJobApplicationsProvider);
      ref.invalidate(jobApplicationsProvider(job.id));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Application submitted successfully.')),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _updateAppStatus(
    String applicationId,
    ApplicationStatus next,
  ) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(jobRepositoryProvider)
          .updateApplicationStatus(applicationId: applicationId, status: next);
      ref.invalidate(jobApplicationsProvider(widget.jobId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Application marked ${next.label}.')),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeJobStatus(JobModel job, JobStatus next) async {
    setState(() => _busy = true);
    try {
      await ref
          .read(jobRepositoryProvider)
          .updateJob(
            JobModel(
              id: job.id,
              contractorId: job.contractorId,
              contractorName: job.contractorName,
              title: job.title,
              description: job.description,
              requiredSkills: job.requiredSkills,
              salary: job.salary,
              salaryUnit: job.salaryUnit,
              location: job.location,
              workersRequired: job.workersRequired,
              startDate: job.startDate,
              duration: job.duration,
              status: next,
              createdAt: job.createdAt,
            ),
          );
      ref.invalidate(jobDetailProvider(job.id));
      ref.invalidate(jobsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Job status updated to ${next.label}.')),
        );
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _archiveJob(JobModel job) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Archive Job?'),
        content: const Text(
          'This closes the job and removes it from public job discovery. Application history is preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Archive'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await ref.read(jobRepositoryProvider).archiveJob(job.id);
      ref.invalidate(jobsProvider);
      ref.invalidate(jobDetailProvider(job.id));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Job archived.')));
        context.go(RoutePaths.jobs);
      }
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLive = ref.watch(isWorkersJobsLiveProvider);
    final authProfile = ref.watch(authenticatedProfileProvider);
    final jobAsync = ref.watch(jobDetailProvider(widget.jobId));

    return jobAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorStateView(
        title: 'Error loading job',
        message: '$e',
        actionLabel: 'Retry',
        onAction: () => ref.invalidate(jobDetailProvider(widget.jobId)),
      ),
      data: (job) {
        if (job == null) {
          return ErrorStateView(
            title: 'Job not found',
            message: 'Could not locate job "${widget.jobId}".',
            actionLabel: 'Back to Jobs',
            onAction: () => context.go(RoutePaths.jobs),
          );
        }

        final isOwnerOrAdmin =
            authProfile != null &&
            (authProfile.id == job.contractorId ||
                authProfile.isActiveSuperAdmin);
        final isWorker =
            authProfile != null &&
            authProfile.hasRole(UserRole.worker) &&
            authProfile.isActive;
        final myAppsAsync = isLive && isWorker
            ? ref.watch(myJobApplicationsProvider)
            : null;
        final existingApp = myAppsAsync?.asData?.value
            .where((a) => a.jobId == job.id)
            .firstOrNull;

        return SingleChildScrollView(
          child: ContentContainer(
            maxWidth: 880,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () => context.go(RoutePaths.jobs),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('All Jobs'),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (!isLive) ...[
                  const DemoDataBanner(),
                  const SizedBox(height: AppSpacing.md),
                ],
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          StatusBadge(
                            label: job.status.label,
                            tone: switch (job.status) {
                              JobStatus.open => StatusBadgeTone.success,
                              JobStatus.inProgress => StatusBadgeTone.info,
                              JobStatus.closed => StatusBadgeTone.neutral,
                            },
                          ),
                          if (job.isArchived)
                            const StatusBadge(
                              label: 'Archived',
                              tone: StatusBadgeTone.warning,
                            ),
                          if (!isLive)
                            StatusBadge(
                              label: '${job.applicantsCount} applicants (demo)',
                              tone: StatusBadgeTone.neutral,
                            ),
                          if (existingApp != null)
                            StatusBadge(
                              label: 'Applied · ${existingApp.status.label}',
                              tone: _appTone(existingApp.status),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(job.title, style: theme.textTheme.headlineMedium),
                      const SizedBox(height: 6),
                      Text(
                        'Posted by ${job.contractorName}',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Wrap(
                        spacing: AppSpacing.lg,
                        runSpacing: AppSpacing.sm,
                        children: [
                          InfoRow(
                            icon: Icons.payments_outlined,
                            label:
                                '${Formatters.currency(job.salary)} / ${job.salaryUnit}',
                          ),
                          InfoRow(
                            icon: Icons.groups_outlined,
                            label: '${job.workersRequired} workers required',
                          ),
                          InfoRow(
                            icon: Icons.calendar_today_outlined,
                            label: 'Starts ${Formatters.date(job.startDate)}',
                          ),
                          InfoRow(
                            icon: Icons.schedule_rounded,
                            label: 'Duration: ${job.duration}',
                          ),
                          InfoRow(
                            icon: Icons.location_on_outlined,
                            label: job.location,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'Required Skills',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final skill in job.requiredSkills)
                            StatusBadge(
                              label: skill,
                              tone: StatusBadgeTone.info,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text('Description', style: theme.textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.xs),
                      Text(job.description, style: theme.textTheme.bodyMedium),
                      const SizedBox(height: AppSpacing.xl),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          if (isLive &&
                              isWorker &&
                              job.status == JobStatus.open &&
                              !job.isArchived &&
                              existingApp == null)
                            AppButton(
                              label: _busy ? 'Submitting...' : 'Apply for Job',
                              variant: AppButtonVariant.accent,
                              onPressed: _busy ? null : () => _apply(job),
                            ),
                          if (isLive && isOwnerOrAdmin && !job.isArchived) ...[
                            AppButton(
                              label: 'Edit Job',
                              icon: Icons.edit_outlined,
                              onPressed: _busy
                                  ? null
                                  : () => context.go(
                                      '${RoutePaths.postJob}?edit=${job.id}',
                                    ),
                            ),
                            PopupMenuButton<JobStatus>(
                              enabled: !_busy,
                              onSelected: (s) => _changeJobStatus(job, s),
                              itemBuilder: (_) => [
                                for (final st in JobStatus.values)
                                  PopupMenuItem(
                                    value: st,
                                    child: Text('Mark ${st.label}'),
                                  ),
                              ],
                              child: const Chip(
                                avatar: Icon(Icons.flag_outlined, size: 16),
                                label: Text('Change Status'),
                              ),
                            ),
                            AppButton(
                              label: 'Archive Job',
                              variant: AppButtonVariant.outline,
                              icon: Icons.archive_outlined,
                              onPressed: _busy ? null : () => _archiveJob(job),
                            ),
                          ],
                          if (!isLive)
                            AppButton(
                              label: 'Apply (Backend Pending)',
                              variant: AppButtonVariant.accent,
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Run with config/env.staging.json to apply to live Supabase jobs.',
                                    ),
                                  ),
                                );
                              },
                            ),
                          AppButton(
                            label: 'Message Contractor',
                            variant: AppButtonVariant.outline,
                            icon: Icons.chat_bubble_outline_rounded,
                            onPressed: () => context.go(RoutePaths.chat),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (isLive && isOwnerOrAdmin) ...[
                  const SizedBox(height: AppSpacing.lg),
                  _SuggestedWorkersPanel(job: job),
                  const SizedBox(height: AppSpacing.lg),
                  _ApplicantsPanel(
                    jobId: job.id,
                    busy: _busy,
                    toneFor: _appTone,
                    onUpdateStatus: _updateAppStatus,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SuggestedWorkersPanel extends ConsumerWidget {
  const _SuggestedWorkersPanel({required this.job});

  final JobModel job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final workersAsync = ref.watch(workersProvider);

    return workersAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
      data: (workers) {
        if (workers.isEmpty) return const SizedBox.shrink();
        final top = ExplainableRecommendationEngine.rankWorkersForJob(
          job: job,
          workers: workers,
        ).take(3).toList();
        return AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Suggested Workers (Rule-Based Score)',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Explainable ranking by skills, availability, experience, and approximate proximity. Not a trained ML model.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final match in top) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(match.item.fullName),
                  subtitle: Text(match.reasons.join(' · ')),
                  trailing: StatusBadge(
                    label: '${match.score}/100',
                    tone: match.score >= 70
                        ? StatusBadgeTone.success
                        : StatusBadgeTone.info,
                  ),
                  onTap: () =>
                      context.go(RoutePaths.workerDetail(match.item.id)),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ApplicantsPanel extends ConsumerWidget {
  const _ApplicantsPanel({
    required this.jobId,
    required this.busy,
    required this.toneFor,
    required this.onUpdateStatus,
  });

  final String jobId;
  final bool busy;
  final StatusBadgeTone Function(ApplicationStatus) toneFor;
  final Future<void> Function(String applicationId, ApplicationStatus status)
  onUpdateStatus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final appsAsync = ref.watch(jobApplicationsProvider(jobId));

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Applicants', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          appsAsync.when(
            loading: () => const LoadingSkeleton(height: 120),
            error: (e, _) => ErrorStateView(
              title: 'Could not load applicants',
              message: '$e',
              actionLabel: 'Retry',
              onAction: () => ref.invalidate(jobApplicationsProvider(jobId)),
            ),
            data: (apps) {
              if (apps.isEmpty) {
                return const EmptyStateView(
                  icon: Icons.groups_outlined,
                  title: 'No applicants yet',
                  description: 'Workers who apply to this job will appear here for shortlisting, acceptance, or rejection.',
                );
              }
              return Column(
                children: [
                  for (final app in apps) ...[
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                        borderRadius: AppSpacing.borderRadiusSm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  app.workerName,
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              StatusBadge(
                                label: app.status.label,
                                tone: toneFor(app.status),
                              ),
                            ],
                          ),
                          if (app.workerExperienceYears != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              '${app.workerExperienceYears} yrs experience · Applied ${Formatters.date(app.createdAt)}',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                          if (app.workerSkills.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final sk in app.workerSkills)
                                  StatusBadge(
                                    label: sk,
                                    tone: StatusBadgeTone.info,
                                  ),
                              ],
                            ),
                          ],
                          if (app.coverNote.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              app.coverNote,
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                          const SizedBox(height: AppSpacing.sm),
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              if (app.status != ApplicationStatus.shortlisted)
                                AppButton(
                                  label: 'Shortlist',
                                  variant: AppButtonVariant.outline,
                                  compact: true,
                                  onPressed: busy
                                      ? null
                                      : () => onUpdateStatus(
                                          app.id,
                                          ApplicationStatus.shortlisted,
                                        ),
                                ),
                              if (app.status != ApplicationStatus.accepted)
                                AppButton(
                                  label: 'Accept',
                                  variant: AppButtonVariant.accent,
                                  compact: true,
                                  onPressed: busy
                                      ? null
                                      : () => onUpdateStatus(
                                          app.id,
                                          ApplicationStatus.accepted,
                                        ),
                                ),
                              if (app.status != ApplicationStatus.rejected)
                                AppButton(
                                  label: 'Reject',
                                  variant: AppButtonVariant.ghost,
                                  compact: true,
                                  onPressed: busy
                                      ? null
                                      : () => onUpdateStatus(
                                          app.id,
                                          ApplicationStatus.rejected,
                                        ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
