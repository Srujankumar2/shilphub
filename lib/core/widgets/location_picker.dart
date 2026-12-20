import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/theme/app_colors.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_text_field.dart';
import 'package:shilphub/core/widgets/status_badge.dart';
import 'package:shilphub/models/saved_address_model.dart';
import 'package:shilphub/providers/app_providers.dart';

/// Opens the reusable cross-platform location picker dialog.
Future<SavedAddressModel?> showLocationPickerDialog(
  BuildContext context, {
  SavedAddressModel? initialLocation,
}) {
  return showDialog<SavedAddressModel>(
    context: context,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
        child: LocationPickerView(initialLocation: initialLocation),
      ),
    ),
  );
}

/// Reusable location selector supporting:
/// - One-shot "Use Current Location" (no continuous GPS tracking)
/// - Manual address entry (works without GPS permission)
/// - Address search interface (backend geocoding pending)
/// - Tap-to-pin OpenStreetMap selector (`flutter_map`)
/// - Saved delivery & construction site addresses
class LocationPickerView extends ConsumerStatefulWidget {
  const LocationPickerView({super.key, this.initialLocation});

  final SavedAddressModel? initialLocation;

  @override
  ConsumerState<LocationPickerView> createState() => _LocationPickerViewState();
}

class _LocationPickerViewState extends ConsumerState<LocationPickerView> {
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _searchController = TextEditingController();
  AddressType _addressType = AddressType.constructionSite;
  LatLng? _pinned;
  bool _loadingGps = false;
  String? _errorMessage;
  bool _showMap = false;

  @override
  void initState() {
    super.initState();
    final init = widget.initialLocation;
    if (init != null) {
      _addressController.text = init.formattedAddress;
      _cityController.text = init.city;
      _addressType = init.addressType;
      if (init.hasValidCoordinates) {
        _pinned = LatLng(init.latitude, init.longitude);
      }
    }
  }

  @override
  void dispose() {
    _addressController.dispose();
    _cityController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    setState(() {
      _loadingGps = true;
      _errorMessage = null;
    });

    final result = await ref
        .read(locationServiceProvider)
        .getCurrentLocationResult();

    if (!mounted) return;
    setState(() {
      _loadingGps = false;
      if (result.isSuccess && result.address != null) {
        final addr = result.address!;
        _addressController.text = addr.formattedAddress;
        _cityController.text = addr.city;
        _pinned = LatLng(addr.latitude, addr.longitude);
      } else {
        _errorMessage = result.errorMessage ?? 'Unable to read GPS location.';
      }
    });
  }

  void _confirmManualOrPin() {
    final addressText = _addressController.text.trim();
    if (addressText.isEmpty) {
      setState(() {
        _errorMessage = 'Enter an address or select a saved/pinned location.';
      });
      return;
    }

    final point = _pinned;
    Navigator.of(context).pop(
      SavedAddressModel(
        id: 'selected-${DateTime.now().millisecondsSinceEpoch}',
        userId: ref.read(currentProfileProvider).id,
        label: _cityController.text.trim().isNotEmpty
            ? _cityController.text.trim()
            : addressText,
        addressType: _addressType,
        formattedAddress: addressText,
        city: _cityController.text.trim(),
        latitude: point?.latitude ?? double.nan,
        longitude: point?.longitude ?? double.nan,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final savedAddresses = ref.watch(savedAddressesProvider);
    final mapCenter = _pinned ?? const LatLng(18.5204, 73.8567);

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                color: AppColors.yellowHover,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Select Location',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const Divider(height: AppSpacing.md),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                        label: _showMap ? 'Hide Map Pin' : 'Select on Map',
                        variant: AppButtonVariant.outline,
                        icon: Icons.map_outlined,
                        compact: true,
                        onPressed: () => setState(() => _showMap = !_showMap),
                      ),
                    ],
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    StatusBadge(
                      label: _errorMessage!,
                      tone: StatusBadgeTone.warning,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Saved Addresses (Demo)',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final addr in savedAddresses)
                        ActionChip(
                          avatar: Icon(
                            addr.addressType == AddressType.constructionSite
                                ? Icons.construction_rounded
                                : Icons.local_shipping_outlined,
                            size: 16,
                          ),
                          label: Text(addr.label),
                          onPressed: () => Navigator.of(context).pop(addr),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppTextField(
                    controller: _searchController,
                    label: 'Search Address (Geocoding Backend Pending)',
                    hintText: 'Search landmark, area, or PIN code…',
                    prefixIcon: Icons.search_rounded,
                    onChanged: (_) {},
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Live address autocomplete activates when the backend geocoding service is connected. You can enter an address manually or tap on the map below.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (_showMap) ...[
                    ClipRRect(
                      borderRadius: AppSpacing.borderRadiusMd,
                      child: SizedBox(
                        height: 220,
                        child: FlutterMap(
                          options: MapOptions(
                            initialCenter: mapCenter,
                            initialZoom: 11,
                            onTap: (_, latLng) {
                              setState(() {
                                _pinned = latLng;
                                if (_addressController.text.trim().isEmpty) {
                                  _addressController.text =
                                      'Pinned (${latLng.latitude.toStringAsFixed(4)}, ${latLng.longitude.toStringAsFixed(4)})';
                                }
                              });
                            },
                          ),
                          children: [
                            TileLayer(
                              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.shilphub.app',
                            ),
                            if (_pinned != null)
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: _pinned!,
                                    width: 40,
                                    height: 40,
                                    child: const Icon(
                                      Icons.location_pin,
                                      size: 40,
                                      color: AppColors.primaryNavy,
                                    ),
                                  ),
                                ],
                              ),
                            Align(
                              alignment: Alignment.bottomRight,
                              child: Container(
                                margin: const EdgeInsets.all(6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.88),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  '© OpenStreetMap contributors',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  AppCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Manual Address Entry',
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        DropdownButtonFormField<AddressType>(
                          initialValue: _addressType,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Address Type',
                            isDense: true,
                          ),
                          items: [
                            for (final type in AddressType.values)
                              DropdownMenuItem(
                                value: type,
                                child: Text(type.label),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _addressType = v);
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppTextField(
                          controller: _addressController,
                          label: 'Street / Site Address',
                          hintText: 'e.g., Baner Road, Pune',
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppTextField(
                          controller: _cityController,
                          label: 'City',
                          hintText: 'e.g., Pune',
                        ),
                        if (_pinned != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Coordinates: ${_pinned!.latitude.toStringAsFixed(5)}, ${_pinned!.longitude.toStringAsFixed(5)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppButton(
                label: 'Cancel',
                variant: AppButtonVariant.ghost,
                onPressed: () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: AppSpacing.xs),
              AppButton(
                label: 'Use Address',
                variant: AppButtonVariant.accent,
                onPressed: _confirmManualOrPin,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
