import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/validators.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_text_field.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/models/material_model.dart';
import 'package:shilphub/providers/app_providers.dart';

/// Shared validated Post Material form.
/// Uses `quantity` consistently matching the planned PostgreSQL column.
class PostMaterialScreen extends ConsumerStatefulWidget {
  const PostMaterialScreen({super.key});

  @override
  ConsumerState<PostMaterialScreen> createState() => _PostMaterialScreenState();
}

class _PostMaterialScreenState extends ConsumerState<PostMaterialScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _quantityController = TextEditingController();
  final _locationController = TextEditingController();
  String _category = AppConstants.materialCategories.first;
  String _unit = AppConstants.materialUnits.first;
  String? _statusMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _quantityController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final profile = ref.read(currentProfileProvider);
    final draft = MaterialModel(
      id: 'draft',
      supplierId: profile.id,
      supplierName: profile.fullName,
      supplierPhone: profile.phoneNumber,
      name: _nameController.text.trim(),
      category: _category,
      description: _descriptionController.text.trim(),
      price: double.parse(_priceController.text.trim()),
      unit: _unit,
      quantity: int.parse(_quantityController.text.trim()),
      location: _locationController.text.trim(),
    );

    try {
      await ref.read(materialRepositoryProvider).createMaterial(draft);
    } on BackendNotConnectedException catch (e) {
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Form validation passed. ${e.message}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      child: ContentContainer(
        maxWidth: AppConstants.maxFormWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextButton.icon(
              onPressed: () => context.go(RoutePaths.materials),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('Back to Materials'),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text('Post a Material', style: theme.textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.sm),
            const DemoDataBanner(
              message: 'Uses DB field "quantity" for available stock. Submission activates once Supabase is connected (Phase 7).',
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      controller: _nameController,
                      label: 'Material Name',
                      hintText: 'e.g., OPC 53 Grade Cement (50 kg)',
                      validator: (v) => Validators.requiredField(
                        v,
                        fieldName: 'Material name',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: [
                        for (final cat in AppConstants.materialCategories)
                          DropdownMenuItem(value: cat, child: Text(cat)),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _category = v);
                      },
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: AppTextField(
                            controller: _priceController,
                            label: 'Price (₹)',
                            keyboardType: TextInputType.number,
                            validator: (v) => Validators.positiveNumber(
                              v,
                              fieldName: 'Price',
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _unit,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Unit',
                            ),
                            items: [
                              for (final u in AppConstants.materialUnits)
                                DropdownMenuItem(value: u, child: Text(u)),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _unit = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      controller: _quantityController,
                      label: 'Available Quantity (quantity)',
                      hintText: 'e.g., 500',
                      keyboardType: TextInputType.number,
                      validator: (v) => Validators.positiveInt(
                        v,
                        fieldName: 'Available quantity',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      controller: _locationController,
                      label: 'Location',
                      hintText: 'e.g., Pune, Maharashtra',
                      validator: (v) =>
                          Validators.requiredField(v, fieldName: 'Location'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      controller: _descriptionController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText:
                            'Grade, brand, packaging, and delivery notes.',
                      ),
                      validator: (v) =>
                          Validators.requiredField(v, fieldName: 'Description'),
                    ),
                    if (_statusMessage != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      DemoDataBanner(message: _statusMessage),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    AppButton(
                      label: 'Validate & Preview Submission',
                      variant: AppButtonVariant.accent,
                      isExpanded: true,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
