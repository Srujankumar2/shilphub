import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/validators.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_text_field.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/models/equipment_model.dart';
import 'package:shilphub/providers/app_providers.dart';

/// Shared validated Post Equipment form.
/// Uses `rental_price` and `price_unit` consistently matching the DB schema.
class PostEquipmentScreen extends ConsumerStatefulWidget {
  const PostEquipmentScreen({super.key});

  @override
  ConsumerState<PostEquipmentScreen> createState() =>
      _PostEquipmentScreenState();
}

class _PostEquipmentScreenState extends ConsumerState<PostEquipmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _locationController = TextEditingController();
  String _category = AppConstants.equipmentCategories.first;
  PriceUnit _priceUnit = PriceUnit.daily;
  String? _statusMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final profile = ref.read(currentProfileProvider);
    final draft = EquipmentModel(
      id: 'draft',
      ownerId: profile.id,
      ownerName: profile.fullName,
      ownerPhone: profile.phoneNumber,
      name: _nameController.text.trim(),
      category: _category,
      description: _descriptionController.text.trim(),
      rentalPrice: double.parse(_priceController.text.trim()),
      priceUnit: _priceUnit,
      isAvailable: true,
      location: _locationController.text.trim(),
    );

    try {
      await ref.read(equipmentRepositoryProvider).createEquipment(draft);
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
              onPressed: () => context.go(RoutePaths.equipment),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('Back to Equipment'),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text('Post Equipment', style: theme.textTheme.headlineMedium),
            const SizedBox(height: AppSpacing.sm),
            const DemoDataBanner(
              message: 'Uses DB fields "rental_price" and "price_unit" (hourly/daily/weekly). Submission activates in Phase 7.',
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
                      label: 'Equipment Name',
                      hintText: 'e.g., 20-Ton Hydraulic Excavator',
                      validator: (v) => Validators.requiredField(
                        v,
                        fieldName: 'Equipment name',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: [
                        for (final cat in AppConstants.equipmentCategories)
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
                            label: 'Rental Price (rental_price ₹)',
                            keyboardType: TextInputType.number,
                            validator: (v) => Validators.positiveNumber(
                              v,
                              fieldName: 'Rental price',
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: DropdownButtonFormField<PriceUnit>(
                            initialValue: _priceUnit,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Unit (price_unit)',
                            ),
                            items: [
                              for (final u in PriceUnit.values)
                                DropdownMenuItem(
                                  value: u,
                                  child: Text(u.shortLabel),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) setState(() => _priceUnit = v);
                            },
                          ),
                        ),
                      ],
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
                        hintText: 'Model year, capacity, operator availability, and transport terms.',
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
