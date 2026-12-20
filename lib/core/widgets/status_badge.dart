import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';

enum StatusBadgeTone { neutral, success, warning, info, error }

/// Compact status pill for readiness indicators and section labels.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = StatusBadgeTone.neutral,
    this.icon,
  });

  final String label;
  final StatusBadgeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final (bg, fg) = switch (tone) {
      StatusBadgeTone.success => (
        isDark ? const Color(0xFF064E3B) : AppColors.successSoft,
        isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
      ),
      StatusBadgeTone.warning => (
        isDark ? const Color(0xFF78350F) : AppColors.warningSoft,
        isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
      ),
      StatusBadgeTone.info => (
        isDark ? const Color(0xFF0C4A6E) : AppColors.infoSoft,
        isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1),
      ),
      StatusBadgeTone.error => (
        isDark ? const Color(0xFF7F1D1D) : AppColors.errorSoft,
        isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
      ),
      StatusBadgeTone.neutral => (
        theme.colorScheme.surfaceContainerHighest,
        theme.colorScheme.onSurfaceVariant,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm - 2,
        vertical: AppSpacing.xxs + 1,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppSpacing.borderRadiusPill,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: AppSpacing.xxs + 1),
          ],
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              style: theme.textTheme.labelSmall?.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
