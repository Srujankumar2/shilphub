import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/core/responsive/breakpoints.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_logo.dart';
import 'package:shilphub/core/widgets/empty_state_view.dart';
import 'package:shilphub/core/widgets/error_state_view.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/features/admin/domain/admin_section.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/repositories/supabase/supabase_admin_repository.dart';

/// Responsive Super Admin Dashboard covering all 17 approved sections.
///
/// Connects directly to authorized Supabase queries and audited RPCs when a
/// live backend client is initialized. Exposes zero passwords/tokens,
/// prohibits unrestricted impersonation, and never accesses private messages.
class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key, this.sectionSlug});

  final String? sectionSlug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeSection = AdminSection.fromSlug(sectionSlug);
    final isDesktop = Breakpoints.isDesktop(context);
    final adminRepo = ref.watch(adminRepositoryProvider);
    final isLive = adminRepo != null;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Exit Admin',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.go(RoutePaths.home),
        ),
        title: const Row(
          children: [
            AppLogo(size: 28, showWordmark: false),
            SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Text(
                '${AppConstants.appName} Super Admin',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Center(
              child: StatusBadge(
                label: isLive ? 'Live RLS Admin' : 'UI Prep Mode',
                tone: isLive
                    ? StatusBadgeTone.success
                    : StatusBadgeTone.warning,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: isDesktop
            ? Row(
                children: [
                  SizedBox(
                    width: 260,
                    child: _AdminSidebar(activeSection: activeSection),
                  ),
                  const VerticalDivider(width: 1),
                  Expanded(
                    child: _AdminSectionBody(
                      section: activeSection,
                      adminRepo: adminRepo,
                    ),
                  ),
                ],
              )
            : Column(
                children: [
                  _MobileSectionPicker(activeSection: activeSection),
                  const Divider(height: 1),
                  Expanded(
                    child: _AdminSectionBody(
                      section: activeSection,
                      adminRepo: adminRepo,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _AdminSidebar extends StatelessWidget {
  const _AdminSidebar({required this.activeSection});

  final AdminSection activeSection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Material(
      color: theme.colorScheme.surface,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.sm),
        children: [
          for (final section in AdminSection.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: ListTile(
                dense: true,
                selected: section == activeSection,
                selectedTileColor: isDark
                    ? AppColors.darkSurfaceVariant
                    : AppColors.yellowSoft,
                shape: const RoundedRectangleBorder(
                  borderRadius: AppSpacing.borderRadiusSm,
                ),
                leading: Icon(
                  section.icon,
                  size: 19,
                  color: section == activeSection
                      ? (isDark
                            ? AppColors.constructionYellow
                            : AppColors.primaryNavy)
                      : theme.colorScheme.onSurfaceVariant,
                ),
                title: Text(
                  section.title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontSize: 13,
                    fontWeight: section == activeSection
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: section == activeSection
                        ? (isDark
                              ? AppColors.constructionYellow
                              : AppColors.primaryNavy)
                        : theme.colorScheme.onSurface,
                  ),
                ),
                onTap: () => context.go(RoutePaths.adminSection(section.slug)),
              ),
            ),
        ],
      ),
    );
  }
}

class _MobileSectionPicker extends StatelessWidget {
  const _MobileSectionPicker({required this.activeSection});

  final AdminSection activeSection;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        itemCount: AdminSection.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final section = AdminSection.values[index];
          return ChoiceChip(
            label: Text(section.title),
            selected: section == activeSection,
            onSelected: (_) =>
                context.go(RoutePaths.adminSection(section.slug)),
          );
        },
      ),
    );
  }
}

class _AdminSectionBody extends StatelessWidget {
  const _AdminSectionBody({required this.section, required this.adminRepo});

  final AdminSection section;
  final SupabaseAdminRepository? adminRepo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final repo = adminRepo;

    return SingleChildScrollView(
      padding: Breakpoints.pagePadding(context),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(section.icon, size: 26, color: AppColors.yellowHover),
                const SizedBox(width: AppSpacing.xs + 2),
                Expanded(
                  child: Text(
                    section.title,
                    style: theme.textTheme.headlineMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(section.description, style: theme.textTheme.bodyMedium),
            const SizedBox(height: AppSpacing.md),
            if (repo == null) ...[
              const DemoDataBanner(
                message: 'UI Preparation Only · Launch with config/env.staging.json to connect live Supabase Super Admin queries & audited RPCs.',
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            switch (section) {
              AdminSection.overview => _OverviewPanel(repo: repo),
              AdminSection.users ||
              AdminSection.profileInspection ||
              AdminSection.verification ||
              AdminSection.suspensions ||
              AdminSection.roles ||
              AdminSection.suppliers => _LiveUsersPanel(
                repo: repo,
                section: section,
              ),
              AdminSection.reports => _LiveReportsPanel(repo: repo),
              AdminSection.auditLogs => _LiveAuditLogsPanel(repo: repo),
              AdminSection.workers => _LiveTablePanel(
                repo: repo,
                table: 'worker_profiles',
                columns: 'id, location, experience_years, expected_wage, wage_unit, is_available, created_at',
                section: section,
              ),
              AdminSection.jobs => _LiveTablePanel(
                repo: repo,
                table: 'jobs',
                columns: 'id, title, location, salary, salary_unit, status, workers_required, created_at',
                section: section,
              ),
              AdminSection.materials => _LiveTablePanel(
                repo: repo,
                table: 'materials',
                columns: 'id, name, category, location, price, unit, quantity, created_at',
                section: section,
              ),
              AdminSection.equipment => _LiveTablePanel(
                repo: repo,
                table: 'equipment',
                columns: 'id, name, category, location, rental_price, price_unit, is_available, created_at',
                section: section,
              ),
              AdminSection.orders => _LiveTablePanel(
                repo: repo,
                table: 'orders',
                columns: 'id, status, total_amount, fulfillment_method, delivery_location, created_at',
                section: section,
              ),
              AdminSection.rentals => _LiveTablePanel(
                repo: repo,
                table: 'rentals',
                columns: 'id, status, duration_units, price_unit, estimated_amount, fulfillment_method, created_at',
                section: section,
              ),
              AdminSection.aiSettings => const _AiSettingsPanel(),
              AdminSection.settings => const _SecurityBoundaryPanel(
                title: 'Administrative Security & Governance Guardrails',
                rules: [
                  'Backend role verification uses user_roles + Supabase Row Level Security (RLS).',
                  'Self-assignment of super_admin privileges is blocked at signup and table level.',
                  'Last active Super Admin is protected by an advisory transaction lock.',
                  'All privileged mutations emit immutable audit_logs entries.',
                  'Private user-to-user conversations are never exposed in the admin panel.',
                  'Location features exclude continuous background GPS tracking.',
                ],
              ),
            },
          ],
        ),
      ),
    );
  }
}

class _OverviewPanel extends StatelessWidget {
  const _OverviewPanel({required this.repo});

  final SupabaseAdminRepository? repo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final r = repo;
    if (r == null) {
      return _buildGrid(theme, const {
        'users': '—',
        'jobs': '—',
        'materials': '—',
        'reports': '—',
      });
    }
    return FutureBuilder<Map<String, int>>(
      future: r.fetchOverviewCounts(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingSkeleton(height: 160);
        }
        final c = snapshot.data ?? const {};
        return _buildGrid(theme, {
          'users': '${c['users'] ?? 0}',
          'jobs': '${c['jobs'] ?? 0}',
          'materials': '${c['materials'] ?? 0}',
          'reports': '${c['reports'] ?? 0}',
        }, extra: c);
      },
    );
  }

  Widget _buildGrid(
    ThemeData theme,
    Map<String, String> values, {
    Map<String, int>? extra,
  }) {
    final cards = [
      ('Registered Users', values['users'] ?? '—', 'profiles'),
      ('Jobs Posted', values['jobs'] ?? '—', 'jobs'),
      ('Materials Listed', values['materials'] ?? '—', 'materials'),
      ('Open Reports', values['reports'] ?? '—', 'reports'),
      if (extra != null) ...[
        ('Equipment', '${extra['equipment'] ?? 0}', 'equipment'),
        ('Orders', '${extra['orders'] ?? 0}', 'orders'),
        ('Rentals', '${extra['rentals'] ?? 0}', 'rentals'),
      ],
    ];
    return ResponsiveCardGrid(
      minDesktopColumns: 4,
      children: [
        for (final (label, val, note) in cards)
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.bodySmall),
                const SizedBox(height: 6),
                Text(val, style: theme.textTheme.headlineLarge),
                const SizedBox(height: 4),
                Text(note, style: theme.textTheme.labelSmall),
              ],
            ),
          ),
      ],
    );
  }
}

class _LiveUsersPanel extends StatefulWidget {
  const _LiveUsersPanel({required this.repo, required this.section});

  final SupabaseAdminRepository? repo;
  final AdminSection section;

  @override
  State<_LiveUsersPanel> createState() => _LiveUsersPanelState();
}

class _LiveUsersPanelState extends State<_LiveUsersPanel> {
  int _reloadToken = 0;

  Future<void> _runAction(Future<void> Function() action, String okMsg) async {
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(okMsg)));
      setState(() => _reloadToken++);
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    if (repo == null) return _PendingTablePanel(section: widget.section);

    return FutureBuilder<List<Map<String, dynamic>>>(
      key: ValueKey('users-$_reloadToken-${widget.section.slug}'),
      future: repo.fetchUsersWithRoles(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingSkeleton(height: 200);
        }
        if (snapshot.hasError) {
          return ErrorStateView(
            title: 'Could not load users',
            message: '${snapshot.error}',
            actionLabel: 'Retry',
            onAction: () => setState(() => _reloadToken++),
          );
        }
        var users = snapshot.data ?? const [];
        if (widget.section == AdminSection.suppliers) {
          users = users
              .where((u) => (u['roles'] as List<dynamic>).contains('supplier'))
              .toList();
        }
        if (users.isEmpty) {
          return const EmptyStateView(
            icon: Icons.people_outline_rounded,
            title: 'No matching users',
            description: 'No accounts found for this view.',
          );
        }

        return Column(
          children: [
            for (final u in users) ...[
              _UserAdminCard(
                user: u,
                section: widget.section,
                onVerify: (verified) => _runAction(
                  () => repo.setVerification(u['id'] as String, verified),
                  verified ? 'Account verified.' : 'Verification removed.',
                ),
                onStatus: (status) => _runAction(
                  () => repo.setAccountStatus(
                    u['id'] as String,
                    status,
                    reason: 'Admin panel action',
                  ),
                  'Account status updated to ${status.label}.',
                ),
                onAssignRole: (role) => _runAction(
                  () => repo.assignRole(u['id'] as String, role),
                  'Assigned ${role.label}.',
                ),
                onRevokeRole: (role) => _runAction(
                  () => repo.revokeRole(u['id'] as String, role),
                  'Revoked ${role.label}.',
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
        );
      },
    );
  }
}

class _UserAdminCard extends StatelessWidget {
  const _UserAdminCard({
    required this.user,
    required this.section,
    required this.onVerify,
    required this.onStatus,
    required this.onAssignRole,
    required this.onRevokeRole,
  });

  final Map<String, dynamic> user;
  final AdminSection section;
  final void Function(bool verified) onVerify;
  final void Function(AccountStatus status) onStatus;
  final void Function(UserRole role) onAssignRole;
  final void Function(UserRole role) onRevokeRole;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roles = (user['roles'] as List<dynamic>? ?? const [])
        .map((e) => UserRole.fromDb(e.toString()))
        .toList();
    final status = AccountStatus.fromDb(user['account_status'] as String?);
    final verified = (user['is_verified'] as bool?) ?? false;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (user['full_name'] as String?) ?? 'User',
                      style: theme.textTheme.titleMedium,
                    ),
                    Text(
                      '${user['email'] ?? ''} · ${user['location'] ?? ''}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              StatusBadge(
                label: status.label,
                tone: status == AccountStatus.active
                    ? StatusBadgeTone.success
                    : StatusBadgeTone.error,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final r in roles)
                StatusBadge(
                  label: r.label,
                  tone: r.isAdmin
                      ? StatusBadgeTone.warning
                      : StatusBadgeTone.info,
                ),
              if (verified)
                const StatusBadge(
                  label: 'Verified',
                  tone: StatusBadgeTone.success,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              if (section == AdminSection.verification ||
                  section == AdminSection.users)
                AppButton(
                  label: verified ? 'Unverify' : 'Verify',
                  variant: AppButtonVariant.outline,
                  compact: true,
                  onPressed: () => onVerify(!verified),
                ),
              if (section == AdminSection.suspensions ||
                  section == AdminSection.users)
                AppButton(
                  label: status == AccountStatus.suspended
                      ? 'Reactivate'
                      : 'Suspend',
                  variant: AppButtonVariant.outline,
                  compact: true,
                  onPressed: () => onStatus(
                    status == AccountStatus.suspended
                        ? AccountStatus.active
                        : AccountStatus.suspended,
                  ),
                ),
              if (section == AdminSection.roles) ...[
                for (final role in UserRole.values)
                  roles.contains(role)
                      ? AppButton(
                          label: 'Revoke ${role.label}',
                          variant: AppButtonVariant.ghost,
                          compact: true,
                          onPressed: () => onRevokeRole(role),
                        )
                      : AppButton(
                          label: 'Grant ${role.label}',
                          variant: AppButtonVariant.outline,
                          compact: true,
                          onPressed: () => onAssignRole(role),
                        ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _LiveReportsPanel extends StatefulWidget {
  const _LiveReportsPanel({required this.repo});

  final SupabaseAdminRepository? repo;

  @override
  State<_LiveReportsPanel> createState() => _LiveReportsPanelState();
}

class _LiveReportsPanelState extends State<_LiveReportsPanel> {
  int _reloadToken = 0;

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    if (repo == null) {
      return const _PendingTablePanel(section: AdminSection.reports);
    }
    return FutureBuilder<List<Map<String, dynamic>>>(
      key: ValueKey('reports-$_reloadToken'),
      future: repo.fetchReports(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingSkeleton(height: 160);
        }
        if (snapshot.hasError) {
          return ErrorStateView(
            title: 'Could not load reports',
            message: '${snapshot.error}',
            actionLabel: 'Retry',
            onAction: () => setState(() => _reloadToken++),
          );
        }
        final rows = snapshot.data ?? const [];
        if (rows.isEmpty) {
          return const EmptyStateView(
            icon: Icons.flag_outlined,
            title: 'No reported content',
            description: 'The moderation queue is currently empty.',
          );
        }
        return Column(
          children: [
            for (final r in rows) ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${r['target_type']} · ${r['target_id']}',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        StatusBadge(
                          label: (r['status'] as String?) ?? 'open',
                          tone: StatusBadgeTone.warning,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text((r['reason'] as String?) ?? ''),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      children: [
                        AppButton(
                          label: 'Resolve',
                          compact: true,
                          onPressed: () async {
                            await repo.updateReportStatus(
                              reportId: r['id'] as String,
                              status: ReportStatus.resolved,
                            );
                            if (mounted) setState(() => _reloadToken++);
                          },
                        ),
                        AppButton(
                          label: 'Dismiss',
                          variant: AppButtonVariant.outline,
                          compact: true,
                          onPressed: () async {
                            await repo.updateReportStatus(
                              reportId: r['id'] as String,
                              status: ReportStatus.dismissed,
                            );
                            if (mounted) setState(() => _reloadToken++);
                          },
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
    );
  }
}

class _LiveAuditLogsPanel extends StatelessWidget {
  const _LiveAuditLogsPanel({required this.repo});

  final SupabaseAdminRepository? repo;

  @override
  Widget build(BuildContext context) {
    final r = repo;
    if (r == null) {
      return const _PendingTablePanel(section: AdminSection.auditLogs);
    }
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: r.fetchAuditLogs(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingSkeleton(height: 160);
        }
        if (snapshot.hasError) {
          return ErrorStateView(
            title: 'Could not load audit logs',
            message: '${snapshot.error}',
          );
        }
        final logs = snapshot.data ?? const [];
        if (logs.isEmpty) {
          return const EmptyStateView(
            icon: Icons.history_rounded,
            title: 'No audit logs yet',
            description: 'Sensitive admin actions appear here automatically.',
          );
        }
        return Column(
          children: [
            for (final log in logs) ...[
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${log['action']} (${log['target_type']})',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        Text(
                          '${log['created_at'] ?? ''}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${log['summary'] ?? log['target_id']}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
          ],
        );
      },
    );
  }
}

class _LiveTablePanel extends StatelessWidget {
  const _LiveTablePanel({
    required this.repo,
    required this.table,
    required this.columns,
    required this.section,
  });

  final SupabaseAdminRepository? repo;
  final String table;
  final String columns;
  final AdminSection section;

  @override
  Widget build(BuildContext context) {
    final r = repo;
    if (r == null) return _PendingTablePanel(section: section);
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: r.fetchTablePreview(table, columns),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingSkeleton(height: 160);
        }
        if (snapshot.hasError) {
          return ErrorStateView(
            title: 'Could not load $table',
            message: '${snapshot.error}',
          );
        }
        final rows = snapshot.data ?? const [];
        if (rows.isEmpty) {
          return EmptyStateView(
            icon: section.icon,
            title: 'No records in $table',
            description: 'Live records appear here as users create them.',
          );
        }
        return Column(
          children: [
            for (final row in rows) ...[
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: 6,
                  children: [
                    for (final entry in row.entries)
                      Text(
                        '${entry.key}: ${entry.value ?? '—'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
            ],
          ],
        );
      },
    );
  }
}

class _AiSettingsPanel extends StatelessWidget {
  const _AiSettingsPanel();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AiFeatureNotice(
          icon: Icons.auto_graph_outlined,
          title:
              'Two Approved AI Features Only (Explainable Rule-Based Scoring)',
          description: 'Transparent weighted scoring is implemented in lib/services/explainable_ai_services.dart. These are rule-based recommendation engines, not trained ML models. No AI Assistant or chatbot exists.',
        ),
        const SizedBox(height: AppSpacing.md),
        ResponsiveCardGrid(
          minDesktopColumns: 2,
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AI Worker–Job Matching',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Weights: skills overlap (45 pts), availability (20 pts), experience (20 pts), approximate proximity (15 pts).',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AI Material & Supplier Recommendation',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Weights: stock availability (35 pts), price competitiveness (30 pts), approximate proximity (25 pts), verified supplier (10 pts).',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SecurityBoundaryPanel extends StatelessWidget {
  const _SecurityBoundaryPanel({required this.title, required this.rules});

  final String title;
  final List<String> rules;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          for (final rule in rules)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.verified_outlined,
                    size: 17,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(rule, style: theme.textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PendingTablePanel extends StatelessWidget {
  const _PendingTablePanel({required this.section});

  final AdminSection section;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        children: [
          Icon(
            section.icon,
            size: 38,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'No live records loaded yet',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            'This management module connects to Supabase PostgreSQL queries '
            'and RLS-enforced administrative RPCs when running against staging or production.',
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
