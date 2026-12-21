import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/services/marketplace_storage_service.dart';

/// Reusable image selection, validation, and preview widget for marketplace
/// posting/editing forms. Compatible with Flutter Web and Android (byte-based).
class MarketplaceImagePicker extends StatelessWidget {
  const MarketplaceImagePicker({
    super.key,
    required this.label,
    required this.selectedImage,
    required this.onImageSelected,
    required this.onImageRemoved,
    required this.onValidationError,
    this.existingImageUrl,
    this.isUploading = false,
    this.errorMessage,
  });

  final String label;
  final ValidatedImageFile? selectedImage;
  final String? existingImageUrl;
  final ValueChanged<ValidatedImageFile> onImageSelected;
  final VoidCallback onImageRemoved;
  final ValueChanged<String> onValidationError;
  final bool isUploading;
  final String? errorMessage;

  Future<void> _pickImage() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      final validated = MarketplaceStorageService.validateImageBytes(
        bytes: bytes,
        originalFileName: file.name,
      );
      onImageSelected(validated);
    } on AppException catch (e) {
      onValidationError(e.message);
    } catch (_) {
      onValidationError('Could not select image. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasExisting =
        existingImageUrl != null && existingImageUrl!.trim().isNotEmpty;
    final hasSelection = selectedImage != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          'Optional · JPEG, PNG, or WebP · Max 5 MB',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.xs),
        if (hasSelection || hasExisting) ...[
          ClipRRect(
            borderRadius: AppSpacing.borderRadiusSm,
            child: Container(
              height: 160,
              width: double.infinity,
              color: theme.colorScheme.surfaceContainerHighest,
              child: hasSelection
                  ? Image.memory(
                      selectedImage!.bytes,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Center(
                        child: Icon(Icons.broken_image_outlined, size: 36),
                      ),
                    )
                  : Image.network(
                      existingImageUrl!.trim(),
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Center(
                        child: Icon(Icons.broken_image_outlined, size: 36),
                      ),
                    ),
            ),
          ),
          if (hasSelection) ...[
            const SizedBox(height: 4),
            Text(
              '${selectedImage!.fileName} (${(selectedImage!.sizeBytes / 1024).toStringAsFixed(1)} KB · ${selectedImage!.mimeType})',
              style: theme.textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
        ],
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            AppButton(
              label: isUploading
                  ? 'Uploading...'
                  : (hasSelection || hasExisting
                        ? 'Replace Image'
                        : 'Select Image'),
              variant: AppButtonVariant.outline,
              icon: Icons.add_photo_alternate_outlined,
              isLoading: isUploading,
              compact: true,
              onPressed: isUploading ? null : _pickImage,
            ),
            if (hasSelection)
              AppButton(
                label: 'Remove',
                variant: AppButtonVariant.outline,
                icon: Icons.delete_outline_rounded,
                compact: true,
                onPressed: isUploading ? null : onImageRemoved,
              ),
          ],
        ),
        if (errorMessage != null && errorMessage!.trim().isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            errorMessage!,
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.error),
          ),
        ],
      ],
    );
  }
}
