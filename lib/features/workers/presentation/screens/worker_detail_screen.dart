import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/formatters.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/error_state_view.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/features/workers/presentation/widgets/worker_profile_editor_dialog.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';

class WorkerDetailScreen extends ConsumerWidget {
  const WorkerDetailScreen({super.key, required this.workerId});

  final String workerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isLive = ref.watch(isWorkersJobsLiveProvider);
    final authProfile = ref.watch(authenticatedProfileProvider);
    final workerAsync = ref.watch(workerDetailProvider(workerId));

    return workerAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorStateView(
        title: 'Error loading worker',
        message: '$e',
        actionLabel: 'Retry',
        onAction: () => ref.invalidate(workerDetailProvider(workerId)),
      ),
      data: (worker) {
        if (worker == null) {
          return ErrorStateView(
            title: 'Worker not found',
            message: 'Could not locate worker profile "$workerId".',
            actionLabel: 'Back to Workers',
            onAction: () => context.go(RoutePaths.workers),
          );
        }

        final isOwner =
            authProfile != null && authProfile.id == worker.profileId;

        return SingleChildScrollView(
          child: ContentContainer(
            maxWidth: 880,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () => context.go(RoutePaths.workers),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('All Workers'),
                ),
                const SizedBox(height: AppSpacing.sm),
                if (!isLive) ...[
                  const DemoDataBanner(),
                  const SizedBox(height: AppSpacing.md),
                ],
                AppCard(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: AppColors.primaryNavy,
                            child: Text(
                              worker.fullName.trim().isNotEmpty
                                  ? worker.fullName
                                        .trim()
                                        .characters
                                        .first
                                        .toUpperCase()
                                  : 'W',
                              style: const TextStyle(
                                color: AppColors.constructionYellow,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      worker.fullName,
                                      style: theme.textTheme.headlineMedium,
                                    ),
                                    if (worker.isVerified)
                                      const StatusBadge(
                                        label: 'Verified',
                                        tone: StatusBadgeTone.success,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                InfoRow(
                                  icon: Icons.location_on_outlined,
                                  label:
                                      '${worker.location} · Service radius ${worker.serviceRadiusKm} km',
                                ),
                                const SizedBox(height: 8),
                                StatusBadge(
                                  label: worker.isAvailable
                                      ? 'Available for hire'
                                      : 'Currently occupied',
                                  tone: worker.isAvailable
                                      ? StatusBadgeTone.success
                                      : StatusBadgeTone.neutral,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Wrap(
                        spacing: AppSpacing.lg,
                        runSpacing: AppSpacing.sm,
                        children: [
                          InfoRow(
                            icon: Icons.payments_outlined,
                            label:
                                'Expected wage: ${Formatters.currency(worker.expectedWage)} / ${worker.wageUnit}',
                          ),
                          InfoRow(
                            icon: Icons.timeline_rounded,
                            label: '${worker.experienceYears} years experience',
                          ),
                          InfoRow(
                            icon: Icons.star_outline_rounded,
                            label:
                                '${worker.rating} (${worker.completedJobs} completed jobs)',
                          ),
                          InfoRow(
                            icon: Icons.shield_outlined,
                            label: worker.phoneNumber.isNotEmpty
                                ? worker.phoneNumber
                                : 'Phone hidden for privacy — use Chat',
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text('Skills', style: theme.textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final skill in worker.skills)
                            StatusBadge(
                              label: skill,
                              tone: StatusBadgeTone.info,
                            ),
                        ],
                      ),
                      if (worker.bio != null && worker.bio!.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Text('About', style: theme.textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.xs),
                        Text(worker.bio!, style: theme.textTheme.bodyMedium),
                      ],
                      const SizedBox(height: AppSpacing.xl),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          if (isLive && isOwner)
                            AppButton(
                              label: 'Edit My Profile',
                              variant: AppButtonVariant.accent,
                              icon: Icons.edit_outlined,
                              onPressed: () async {
                                final saved =
                                    await showWorkerProfileEditorDialog(
                                      context,
                                      userProfile: authProfile,
                                      existing: worker,
                                    );
                                if (saved && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Worker profile updated.'),
                                    ),
                                  );
                                }
                              },
                            ),
                          AppButton(
                            label: 'Contact Worker',
                            icon: Icons.chat_bubble_outline_rounded,
                            onPressed: () => context.go(RoutePaths.chat),
                          ),
                          AppButton(
                            label: 'View Jobs',
                            variant: AppButtonVariant.outline,
                            onPressed: () => context.go(RoutePaths.jobs),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
