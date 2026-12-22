import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_logo.dart';

/// Official Android app download page (`/download`).
///
/// Mirrors the standalone static landing page at `web/download/index.html`.
/// Permanent URL: `https://shilphub.pages.dev/download`.
class DownloadScreen extends StatelessWidget {
  const DownloadScreen({super.key});

  static const String permanentUrl = 'https://shilphub.pages.dev/download';
  static const String releaseBaseUrl =
      'https://github.com/Srujankumar2/shilphub-downloads/releases/download/v1.0.0';
  static const String releaseTagUrl =
      'https://github.com/Srujankumar2/shilphub-downloads/releases/tag/v1.0.0';
  static const String universalApkUrl =
      '$releaseBaseUrl/ShilpHub-v1.0.0-universal.apk';
  static const String arm64ApkUrl = '$releaseBaseUrl/ShilpHub-v1.0.0-arm64.apk';
  static const String armv7ApkUrl = '$releaseBaseUrl/ShilpHub-v1.0.0-armv7.apk';
  static const String x86_64ApkUrl =
      '$releaseBaseUrl/ShilpHub-v1.0.0-x86_64.apk';

  static const String appVersion = '1.0.0+1';
  static const String minAndroid = 'Android 7.0 (API 24)+';
  static const String releaseDate = '2026-12-22';
  static const String universalSize = '61.49 MB (64,472,760 bytes)';
  static const String universalSha256 =
      'CD69EC4408C83274590494DDBE44DF93CDF0348E73D607E690B46A546B1C1326';
  static const String signingCertSha256 =
      'aa4f82a98849f0a38c180ab72b591740c028158843e8e22db289d88de4eb3804';

  static Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isWide = MediaQuery.sizeOf(context).width >= 820;

    return SingleChildScrollView(
      child: ContentContainer(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: isWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: _HeroContent(theme: theme)),
                        const SizedBox(width: AppSpacing.xl),
                        const Expanded(flex: 2, child: _QrInfoCard()),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _HeroContent(theme: theme),
                        const SizedBox(height: AppSpacing.lg),
                        const _QrInfoCard(),
                      ],
                    ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const _VariantsCard(),
            const SizedBox(height: AppSpacing.lg),
            LayoutBuilder(
              builder: (context, constraints) {
                final sideBySide = constraints.maxWidth >= 760;
                const details = _ReleaseDetailsCard();
                const install = _InstallStepsCard();
                if (sideBySide) {
                  return const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: details),
                      SizedBox(width: AppSpacing.lg),
                      Expanded(child: install),
                    ],
                  );
                }
                return const Column(
                  children: [
                    details,
                    SizedBox(height: AppSpacing.md),
                    install,
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroContent extends StatelessWidget {
  const _HeroContent({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppLogo(),
        const SizedBox(height: AppSpacing.md),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.successSoft,
            borderRadius: BorderRadius.circular(999),
          ),
          child: const Text(
            'ANDROID RELEASE · v1.0.0+1',
            style: TextStyle(
              color: AppColors.success,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'ShilpHub for Android',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          AppConstants.tagline,
          style: theme.textTheme.titleMedium?.copyWith(
            color: AppColors.warning,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Access Workers, Jobs, Materials, Suppliers, Equipment, Rentals, Orders, and Chat on Android — synced with the ShilpHub cloud platform.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            FilledButton.icon(
              onPressed: () =>
                  DownloadScreen._openUrl(DownloadScreen.universalApkUrl),
              icon: const Icon(Icons.download_rounded),
              label: const Text('Download Android App (61.49 MB)'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go(RoutePaths.home),
              icon: const Icon(Icons.arrow_back_rounded),
              label: const Text('Return to Website'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        const Text(
          'Recommended: Universal APK works on all Android 7.0+ phones. Smaller device-specific APKs are listed below.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
        ),
      ],
    );
  }
}

class _VariantsCard extends StatelessWidget {
  const _VariantsCard();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      padding: EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Smaller Architecture-Specific Downloads (Optional)',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryNavy,
            ),
          ),
          SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              _VariantTile(
                title: 'ARM64 (64-bit)',
                subtitle: '23.99 MB · Modern Android phones',
                url: DownloadScreen.arm64ApkUrl,
              ),
              _VariantTile(
                title: 'ARMv7 (32-bit)',
                subtitle: '21.99 MB · Older Android phones',
                url: DownloadScreen.armv7ApkUrl,
              ),
              _VariantTile(
                title: 'x86_64',
                subtitle: '25.24 MB · Tablets / emulators',
                url: DownloadScreen.x86_64ApkUrl,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VariantTile extends StatelessWidget {
  const _VariantTile({
    required this.title,
    required this.subtitle,
    required this.url,
  });

  final String title;
  final String subtitle;
  final String url;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.primaryNavy,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          TextButton.icon(
            onPressed: () => DownloadScreen._openUrl(url),
            icon: const Icon(Icons.download_rounded, size: 16),
            label: const Text('Download APK'),
          ),
        ],
      ),
    );
  }
}

class _QrInfoCard extends StatelessWidget {
  const _QrInfoCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: const Column(
        children: [
          Icon(Icons.qr_code_2_rounded, size: 120, color: AppColors.primaryNavy),
          SizedBox(height: AppSpacing.sm),
          Text(
            'Permanent Download URL',
            style: TextStyle(
              color: AppColors.primaryNavy,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          SizedBox(height: 4),
          SelectableText(
            DownloadScreen.permanentUrl,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReleaseDetailsCard extends StatelessWidget {
  const _ReleaseDetailsCard();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Release Details',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryNavy,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const _DetailRow(label: 'Application ID', value: 'com.shilphub.shilphub'),
          const _DetailRow(label: 'Latest Version', value: DownloadScreen.appVersion),
          const _DetailRow(label: 'Universal Size', value: DownloadScreen.universalSize),
          const _DetailRow(label: 'Minimum Android', value: DownloadScreen.minAndroid),
          const _DetailRow(label: 'Release Date', value: DownloadScreen.releaseDate),
          const _DetailRow(label: 'Universal SHA-256', value: DownloadScreen.universalSha256),
          const _DetailRow(label: 'Signing Cert', value: DownloadScreen.signingCertSha256),
          const SizedBox(height: AppSpacing.sm),
          TextButton.icon(
            onPressed: () =>
                DownloadScreen._openUrl(DownloadScreen.releaseTagUrl),
            icon: const Icon(Icons.verified_outlined, size: 16),
            label: const Text('All Checksums & Release Notes'),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(color: AppColors.primaryNavy, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _InstallStepsCard extends StatelessWidget {
  const _InstallStepsCard();

  @override
  Widget build(BuildContext context) {
    const steps = [
      'Scan the QR code or open https://shilphub.pages.dev/download on your Android phone.',
      'Tap Download Android App to download the official signed ShilpHub APK.',
      'Open the downloaded APK and allow installation from your browser if prompted.',
      'Install ShilpHub and sign in with your existing account or register a new role.',
    ];
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'How to Install on Android',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryNavy,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          for (var i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: AppColors.constructionYellow,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        color: AppColors.primaryNavy,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      steps[i],
                      style: const TextStyle(fontSize: 13, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
