import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';

/// Geometric ShilpHub brand mark paired with optional wordmark.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.showWordmark = true,
    this.size = 34,
    this.inverse = false,
  });

  final bool showWordmark;
  final double size;
  final bool inverse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = inverse ? Colors.white : theme.colorScheme.onSurface;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.primaryNavy,
            borderRadius: BorderRadius.circular(size * 0.24),
            border: Border.all(color: AppColors.constructionYellow, width: 1.5),
          ),
          alignment: Alignment.center,
          child: Icon(
            Icons.architecture_rounded,
            size: size * 0.56,
            color: AppColors.constructionYellow,
          ),
        ),
        if (showWordmark) ...[
          const SizedBox(width: AppSpacing.xs + 2),
          RichText(
            text: TextSpan(
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: textColor,
              ),
              children: const [
                TextSpan(text: 'Shilp'),
                TextSpan(
                  text: 'Hub',
                  style: TextStyle(color: AppColors.yellowHover),
                ),
              ],
            ),
          ),
          // Semantic fallback label for accessibility & widget tests
          Semantics(
            label: AppConstants.appName,
            child: const SizedBox.shrink(),
          ),
        ],
      ],
    );
  }
}
