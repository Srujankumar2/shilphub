import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/validators.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_text_field.dart';
import 'package:shilphub/core/widgets/location_picker.dart';
import 'package:shilphub/core/widgets/marketplace_image_picker.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/models/material_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/services/marketplace_storage_service.dart';

/// Shared validated Post Material form with full warehouse location capture.
/// Uses `quantity` consistently matching the PostgreSQL column.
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
  final _warehouseAddressController = TextEditingController();
  final _areaController = TextEditingController();
  final _cityController = TextEditingController();
  final _pinController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();

  String _category = AppConstants.materialCategories.first;
  String _unit = AppConstants.materialUnits.first;
  bool _loadingGps = false;
  bool _submitting = false;
  bool _uploadingImage = false;
  ValidatedImageFile? _selectedImage;
  String? _imageError;
  String? _statusMessage;
  bool _isError = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _quantityController.dispose();
    _warehouseAddressController.dispose();
    _areaController.dispose();
    _cityController.dispose();
    _pinController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    setState(() {
      _loadingGps = true;
      _statusMessage = null;
      _isError = false;
    });
    final result = await ref
        .read(locationServiceProvider)
        .getCurrentLocationResult();
    if (!mounted) return;
    setState(() {
      _loadingGps = false;
      if (result.isSuccess && result.address != null) {
        final a = result.address!;
        _latController.text = a.latitude.toStringAsFixed(6);
        _lngController.text = a.longitude.toStringAsFixed(6);
        if (_warehouseAddressController.text.trim().isEmpty) {
          _warehouseAddressController.text = a.formattedAddress;
        }
        if (_cityController.text.trim().isEmpty && a.city.isNotEmpty) {
          _cityController.text = a.city;
        }
      } else {
        _statusMessage = result.errorMessage ?? 'GPS unavailable.';
        _isError = true;
      }
    });
  }

  Future<void> _pickOnMap() async {
    final picked = await showLocationPickerDialog(
      context,
      title: 'Select Warehouse Location',
      startWithMap: true,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _warehouseAddressController.text = picked.formattedAddress;
      if (picked.city.isNotEmpty) _cityController.text = picked.city;
      if (picked.hasValidCoordinates) {
        _latController.text = picked.latitude.toStringAsFixed(6);
        _lngController.text = picked.longitude.toStringAsFixed(6);
      }
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final latText = _latController.text.trim();
    final lngText = _lngController.text.trim();
    double? lat;
    double? lng;
    if (latText.isNotEmpty || lngText.isNotEmpty) {
      lat = double.tryParse(latText);
      lng = double.tryParse(lngText);
      if (lat == null ||
          lng == null ||
          lat < -90 ||
          lat > 90 ||
          lng < -180 ||
          lng > 180) {
        setState(() {
          _statusMessage = 'Provide both valid latitude (-90..90) and longitude (-180..180), or leave both blank.';
          _isError = true;
        });
        return;
      }
    }

    final isLive = ref.read(isLiveMarketplaceProvider);
    final profile = ref.read(currentProfileProvider);

    final fullWarehouse = [
      _warehouseAddressController.text.trim(),
      _areaController.text.trim(),
      _cityController.text.trim(),
      if (_pinController.text.trim().isNotEmpty)
        'PIN ${_pinController.text.trim()}',
    ].where((p) => p.isNotEmpty).join(', ');

    final publicCityArea = [
      _areaController.text.trim(),
      _cityController.text.trim(),
    ].where((p) => p.isNotEmpty).join(', ');

    setState(() {
      _submitting = true;
      _uploadingImage = isLive && _selectedImage != null;
      _imageError = null;
      _statusMessage = null;
      _isError = false;
    });

    final storage = ref.read(marketplaceStorageServiceProvider);
    StorageUploadResult? uploaded;

    try {
      if (isLive && _selectedImage != null) {
        uploaded = await storage.uploadMarketplaceImage(
          bucket: MarketplaceStorageService.materialImagesBucket,
          image: _selectedImage!,
        );
        if (!mounted) return;
        setState(() => _uploadingImage = false);
      }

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
        location: publicCityArea.isNotEmpty
            ? publicCityArea
            : _warehouseAddressController.text.trim(),
        warehouseAddress: fullWarehouse,
        imageUrl: uploaded?.publicUrl,
        latitude: lat,
        longitude: lng,
      );

      await ref.read(materialRepositoryProvider).createMaterial(draft);
      if (!mounted) return;
      ref.invalidate(materialsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Material posted successfully.')),
      );
      context.go(RoutePaths.materials);
    } on BackendNotConnectedException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _uploadingImage = false;
        _statusMessage = 'Form validation passed. ${e.message}';
        _isError = false;
      });
    } on AppException catch (e) {
      String? cleanupNote;
      if (uploaded != null) {
        cleanupNote = await storage.tryDeleteOwnObject(
          bucket: uploaded.bucket,
          objectPath: uploaded.objectPath,
        );
      }
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _uploadingImage = false;
        _statusMessage = cleanupNote == null
            ? e.message
            : '${e.message} (Uploaded image cleanup failed: $cleanupNote)';
        _isError = true;
      });
    } catch (e) {
      String? cleanupNote;
      if (uploaded != null) {
        cleanupNote = await storage.tryDeleteOwnObject(
          bucket: uploaded.bucket,
          objectPath: uploaded.objectPath,
        );
      }
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _uploadingImage = false;
        final baseMsg = isLive ? 'Failed to post material: $e' : '$e';
        _statusMessage = cleanupNote == null
            ? baseMsg
            : '$baseMsg (Uploaded image cleanup failed: $cleanupNote)';
        _isError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLive = ref.watch(isLiveMarketplaceProvider);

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
            if (!isLive) ...[
              const DemoDataBanner(
                message: 'Uses DB field "quantity" for available stock. Live submission runs when connected to Supabase.',
              ),
              const SizedBox(height: AppSpacing.md),
            ],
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
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Warehouse Location (Origin for Orders)',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        AppButton(
                          label: 'Use Current Location',
                          icon: Icons.my_location_rounded,
                          isLoading: _loadingGps,
                          compact: true,
                          onPressed: _useCurrentLocation,
                        ),
                        AppButton(
                          label: 'Select Location on Map',
                          variant: AppButtonVariant.outline,
                          icon: Icons.map_outlined,
                          compact: true,
                          onPressed: _pickOnMap,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    AppTextField(
                      controller: _warehouseAddressController,
                      label: 'Material Warehouse Address (private)',
                      hintText: 'e.g., Plot 14, MIDC Industrial Estate',
                      validator: (v) => Validators.requiredField(
                        v,
                        fieldName: 'Warehouse address',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            controller: _areaController,
                            label: 'Area / Locality',
                            hintText: 'e.g., Bhosari',
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: AppTextField(
                            controller: _cityController,
                            label: 'City / Town',
                            hintText: 'e.g., Pune',
                            validator: (v) =>
                                Validators.requiredField(v, fieldName: 'City'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            controller: _pinController,
                            label: 'PIN Code (optional)',
                            keyboardType: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: AppTextField(
                            controller: _latController,
                            label: 'Latitude',
                            hintText: '18.5314',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: AppTextField(
                            controller: _lngController,
                            label: 'Longitude',
                            hintText: '73.8446',
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                              signed: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Exact warehouse address & coordinates stay private. Public listings expose only rounded (~1.1 km) approximate locations.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    AppTextField(
                      controller: _descriptionController,
                      label: 'Description',
                      hintText: 'Grade, brand, packaging, and delivery notes.',
                      maxLines: 3,
                      validator: (v) =>
                          Validators.requiredField(v, fieldName: 'Description'),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    MarketplaceImagePicker(
                      label: 'Material Image',
                      selectedImage: _selectedImage,
                      isUploading: _uploadingImage,
                      errorMessage: _imageError,
                      onImageSelected: (img) => setState(() {
                        _selectedImage = img;
                        _imageError = null;
                      }),
                      onImageRemoved: () => setState(() {
                        _selectedImage = null;
                        _imageError = null;
                      }),
                      onValidationError: (msg) =>
                          setState(() => _imageError = msg),
                    ),
                    if (_statusMessage != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      if (_isError)
                        Text(
                          _statusMessage!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: Colors.red.shade700,
                          ),
                        )
                      else
                        DemoDataBanner(message: _statusMessage),
                    ],
                    const SizedBox(height: AppSpacing.lg),
                    AppButton(
                      label: _submitting
                          ? 'Posting...'
                          : (isLive
                                ? 'Post Material'
                                : 'Validate & Preview Submission'),
                      variant: AppButtonVariant.accent,
                      isExpanded: true,
                      onPressed: _submitting ? null : _submit,
                    ),
                    if (_latController.text.isNotEmpty &&
                        _lngController.text.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Coordinates ready for road routing.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.success,
                        ),
                      ),
                    ],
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
