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
import 'package:shilphub/providers/auth_provider.dart';

/// Opens the reusable cross-platform location picker dialog safely via
/// [DialogRoute] and awaits [route.completed] before callers dispose state.
Future<SavedAddressModel?> showLocationPickerDialog(
  BuildContext context, {
  SavedAddressModel? initialLocation,
  String title = 'Select Location',
  bool startWithMap = false,
  bool allowSaveAddress = true,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<SavedAddressModel>(
    context: context,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
    builder: (_) => Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 660, maxHeight: 740),
        child: LocationPickerView(
          initialLocation: initialLocation,
          title: title,
          startWithMap: startWithMap,
          allowSaveAddress: allowSaveAddress,
        ),
      ),
    ),
  );
  final result = await navigator.push<SavedAddressModel>(route);
  await route.completed;
  return result;
}

/// Reusable location selector supporting:
/// - One-shot "Use Current Location" (optional; NO continuous GPS tracking)
/// - Manual address entry (street/area/locality, city, PIN code)
/// - Tap-to-pin / adjustable OpenStreetMap selector (`flutter_map`) with zoom
/// - Saved delivery & construction site addresses from Supabase `saved_addresses`
/// - Option to persist a new saved address to Supabase for authenticated users
class LocationPickerView extends ConsumerStatefulWidget {
  const LocationPickerView({
    super.key,
    this.initialLocation,
    this.title = 'Select Location',
    this.startWithMap = false,
    this.allowSaveAddress = true,
  });

  final SavedAddressModel? initialLocation;
  final String title;
  final bool startWithMap;
  final bool allowSaveAddress;

  @override
  ConsumerState<LocationPickerView> createState() => _LocationPickerViewState();
}

class _LocationPickerViewState extends ConsumerState<LocationPickerView> {
  final _mapController = MapController();
  final _labelController = TextEditingController();
  final _addressController = TextEditingController();
  final _areaController = TextEditingController();
  final _cityController = TextEditingController();
  final _pinController = TextEditingController();
  AddressType _addressType = AddressType.constructionSite;
  LatLng? _pinned;
  bool _loadingGps = false;
  bool _savingAddress = false;
  bool _saveToAccount = false;
  String? _errorMessage;
  late bool _showMap;

  @override
  void initState() {
    super.initState();
    _showMap = widget.startWithMap;
    final init = widget.initialLocation;
    if (init != null) {
      _labelController.text = init.label;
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
    _mapController.dispose();
    _labelController.dispose();
    _addressController.dispose();
    _areaController.dispose();
    _cityController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  void _zoomBy(double delta) {
    try {
      final cam = _mapController.camera;
      _mapController.move(cam.center, (cam.zoom + delta).clamp(3.0, 18.0));
    } catch (_) {}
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
        if (_addressController.text.trim().isEmpty) {
          _addressController.text = addr.formattedAddress;
        }
        if (_cityController.text.trim().isEmpty) {
          _cityController.text = addr.city;
        }
        _pinned = LatLng(addr.latitude, addr.longitude);
        _showMap = true;
      } else {
        _errorMessage = result.errorMessage ?? 'Unable to read GPS location.';
      }
    });
    if (_pinned != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          _mapController.move(_pinned!, 14);
        } catch (_) {}
      });
    }
  }

  String _composeFormattedAddress() {
    final parts = [
      _addressController.text.trim(),
      _areaController.text.trim(),
      _cityController.text.trim(),
      if (_pinController.text.trim().isNotEmpty)
        'PIN ${_pinController.text.trim()}',
    ].where((p) => p.isNotEmpty).toList();
    return parts.join(', ');
  }

  Future<void> _confirmManualOrPin() async {
    final formatted = _composeFormattedAddress();
    if (formatted.isEmpty) {
      setState(() {
        _errorMessage =
            'Enter an address or select a saved or pinned location.';
      });
      return;
    }

    final point = _pinned;
    final authUser = ref.read(authenticatedProfileProvider);
    final label = _labelController.text.trim().isNotEmpty
        ? _labelController.text.trim()
        : (_cityController.text.trim().isNotEmpty
              ? _cityController.text.trim()
              : formatted);

    if (_saveToAccount && authUser != null && point != null) {
      final addrRepo = ref.read(addressRepositoryProvider);
      if (addrRepo != null) {
        setState(() {
          _savingAddress = true;
          _errorMessage = null;
        });
        try {
          await addrRepo.saveAddress(
            userId: authUser.id,
            label: label,
            addressType: _addressType,
            formattedAddress: formatted,
            city: _cityController.text.trim(),
            latitude: point.latitude,
            longitude: point.longitude,
          );
          ref.invalidate(liveSavedAddressesProvider);
        } catch (e) {
          if (!mounted) return;
          setState(() {
            _savingAddress = false;
            _errorMessage = 'Could not save address: $e';
          });
          return;
        }
      }
    }

    if (!mounted) return;
    Navigator.of(context).pop(
      SavedAddressModel(
        id: 'selected-${DateTime.now().millisecondsSinceEpoch}',
        userId: authUser?.id ?? ref.read(currentProfileProvider).id,
        label: label,
        addressType: _addressType,
        formattedAddress: formatted,
        city: _cityController.text.trim(),
        latitude: point?.latitude ?? double.nan,
        longitude: point?.longitude ?? double.nan,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authUser = ref.watch(authenticatedProfileProvider);
    final savedAsync = ref.watch(liveSavedAddressesProvider);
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
                child: Text(widget.title, style: theme.textTheme.titleLarge),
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
                  Text('Saved Addresses', style: theme.textTheme.labelLarge),
                  const SizedBox(height: AppSpacing.xs),
                  savedAsync.when(
                    loading: () => const Text('Loading saved addresses…'),
                    error: (_, _) =>
                        const Text('Could not load saved addresses.'),
                    data: (savedAddresses) {
                      if (savedAddresses.isEmpty) {
                        return Text(
                          'No saved addresses yet. Add one below or pin a location on the map.',
                          style: theme.textTheme.bodySmall,
                        );
                      }
                      return Wrap(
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
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (_showMap) ...[
                    Text(
                      'Tap anywhere on the map to move the pin.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: AppSpacing.borderRadiusMd,
                      child: SizedBox(
                        height: 230,
                        child: Stack(
                          children: [
                            FlutterMap(
                              mapController: _mapController,
                              options: MapOptions(
                                initialCenter: mapCenter,
                                initialZoom: _pinned != null ? 13 : 6,
                                onTap: (_, latLng) {
                                  setState(() {
                                    _pinned = latLng;
                                    if (_addressController.text
                                        .trim()
                                        .isEmpty) {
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
                                      color: Colors.white.withValues(
                                        alpha: 0.88,
                                      ),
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
                            Positioned(
                              right: 8,
                              top: 8,
                              child: Column(
                                children: [
                                  Material(
                                    color: Colors.white.withValues(alpha: 0.92),
                                    borderRadius: BorderRadius.circular(6),
                                    child: IconButton(
                                      tooltip: 'Zoom in',
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.add, size: 18),
                                      onPressed: () => _zoomBy(1),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Material(
                                    color: Colors.white.withValues(alpha: 0.92),
                                    borderRadius: BorderRadius.circular(6),
                                    child: IconButton(
                                      tooltip: 'Zoom out',
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.remove, size: 18),
                                      onPressed: () => _zoomBy(-1),
                                    ),
                                  ),
                                ],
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
                          'Address Details',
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
                          controller: _labelController,
                          label: 'Label (optional)',
                          hintText: 'e.g., Main Warehouse, Baner Site',
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppTextField(
                          controller: _addressController,
                          label: 'Street / Building / Plot Address',
                          hintText: 'e.g., Plot 14, MIDC Road',
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
                            Expanded(
                              child: AppTextField(
                                controller: _areaController,
                                label: 'Area / Locality',
                                hintText: 'e.g., Hadapsar',
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: AppTextField(
                                controller: _cityController,
                                label: 'City / Town',
                                hintText: 'e.g., Pune',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        AppTextField(
                          controller: _pinController,
                          label: 'PIN Code (optional)',
                          hintText: 'e.g., 411028',
                          keyboardType: TextInputType.number,
                        ),
                        if (_pinned != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Pin coordinates: ${_pinned!.latitude.toStringAsFixed(5)}, ${_pinned!.longitude.toStringAsFixed(5)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.success,
                            ),
                          ),
                        ] else ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Tip: Use Current Location or tap on the map so exact road distance & route map can be calculated.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                        if (widget.allowSaveAddress &&
                            authUser != null &&
                            _pinned != null)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            value: _saveToAccount,
                            onChanged: (v) =>
                                setState(() => _saveToAccount = v ?? false),
                            title: const Text('Save to my addresses'),
                          ),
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
                onPressed: _savingAddress
                    ? null
                    : () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: AppSpacing.xs),
              AppButton(
                label: _savingAddress ? 'Saving…' : 'Use Address',
                variant: AppButtonVariant.accent,
                onPressed: _savingAddress ? null : _confirmManualOrPin,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
