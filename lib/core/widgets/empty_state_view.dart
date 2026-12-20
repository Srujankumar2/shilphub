import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/status_badge.dart';

/// Reusable empty/placeholder view for feature modules under development.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.badgeLabel,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? badgeLabel;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: AppSpacing.borderRadiusLg,
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 30, color: colorScheme.primary),
              ),
              if (badgeLabel != null) ...[
                const SizedBox(height: AppSpacing.md),
                StatusBadge(label: badgeLabel!, tone: StatusBadgeTone.warning),
              ],
              const SizedBox(height: AppSpacing.md),
              Text(
                title,
                style: theme.textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                description,
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AppSpacing.lg),
                AppButton(
                  label: actionLabel!,
                  onPressed: onAction,
                  variant: AppButtonVariant.outline,
                  icon: Icons.arrow_back_rounded,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
