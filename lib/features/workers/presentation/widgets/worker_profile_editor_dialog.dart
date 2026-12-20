import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/validators.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_text_field.dart';
import 'package:shilphub/models/profile_model.dart';
import 'package:shilphub/models/worker_profile_model.dart';
import 'package:shilphub/providers/app_providers.dart';

/// Shared create/edit dialog for `public.worker_profiles` on Web and Android.
///
/// Only sends whitelisted writable columns; `rating`, `completed_jobs`,
/// `geo_point`, and `approx_*` remain strictly server-controlled.
Future<bool> showWorkerProfileEditorDialog(
  BuildContext context, {
  required ProfileModel userProfile,
  WorkerProfileModel? existing,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _WorkerProfileEditorDialog(
      userProfile: userProfile,
      existing: existing,
    ),
  );
  return saved ?? false;
}

class _WorkerProfileEditorDialog extends ConsumerStatefulWidget {
  const _WorkerProfileEditorDialog({required this.userProfile, this.existing});

  final ProfileModel userProfile;
  final WorkerProfileModel? existing;

  @override
  ConsumerState<_WorkerProfileEditorDialog> createState() =>
      _WorkerProfileEditorDialogState();
}

class _WorkerProfileEditorDialogState
    extends ConsumerState<_WorkerProfileEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _expCtrl;
  late final TextEditingController _wageCtrl;
  late final TextEditingController _locationCtrl;
  late final TextEditingController _radiusCtrl;
  late final TextEditingController _bioCtrl;
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  late final Set<String> _selectedSkills;
  late String _wageUnit;
  late bool _isAvailable;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _expCtrl = TextEditingController(
      text: (e?.experienceYears ?? 0).toString(),
    );
    _wageCtrl = TextEditingController(
      text: e != null ? e.expectedWage.toStringAsFixed(0) : '',
    );
    _locationCtrl = TextEditingController(
      text: e?.location ?? widget.userProfile.location,
    );
    _radiusCtrl = TextEditingController(
      text: (e?.serviceRadiusKm ?? 25).toString(),
    );
    _bioCtrl = TextEditingController(text: e?.bio ?? '');
    _latCtrl = TextEditingController(
      text: e?.latitude != null ? e!.latitude!.toString() : '',
    );
    _lngCtrl = TextEditingController(
      text: e?.longitude != null ? e!.longitude!.toString() : '',
    );
    _selectedSkills = {...(e?.skills ?? const <String>[])};
    _wageUnit = e?.wageUnit ?? 'day';
    _isAvailable = e?.isAvailable ?? true;
  }

  @override
  void dispose() {
    _expCtrl.dispose();
    _wageCtrl.dispose();
    _locationCtrl.dispose();
    _radiusCtrl.dispose();
    _bioCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedSkills.isEmpty) {
      setState(() => _error = 'Select at least one skill.');
      return;
    }

    final radius = int.tryParse(_radiusCtrl.text.trim());
    if (radius == null || radius <= 0 || radius > 500) {
      setState(() => _error = 'Service radius must be between 1 and 500 km.');
      return;
    }

    final exp = int.tryParse(_expCtrl.text.trim());
    if (exp == null || exp < 0 || exp > 80) {
      setState(() => _error = 'Experience must be between 0 and 80 years.');
      return;
    }

    final latText = _latCtrl.text.trim();
    final lngText = _lngCtrl.text.trim();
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
        setState(
          () => _error = 'Provide both valid latitude (-90..90) and longitude (-180..180), or leave both blank.',
        );
        return;
      }
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final draft = WorkerProfileModel(
      id: widget.existing?.id ?? '',
      profileId: widget.userProfile.id,
      fullName: widget.userProfile.fullName,
      skills: _selectedSkills.toList(),
      experienceYears: exp,
      expectedWage: double.parse(_wageCtrl.text.trim()),
      wageUnit: _wageUnit,
      location: _locationCtrl.text.trim(),
      serviceRadiusKm: radius,
      isAvailable: _isAvailable,
      phoneNumber: '',
      bio: _bioCtrl.text.trim(),
      latitude: lat,
      longitude: lng,
    );

    try {
      final repo = ref.read(workerRepositoryProvider);
      if (widget.existing == null) {
        await repo.createWorkerProfile(draft);
      } else {
        await repo.updateWorkerProfile(draft);
      }
      ref.invalidate(workersProvider);
      ref.invalidate(myWorkerProfileProvider);
      if (widget.existing != null) {
        ref.invalidate(workerDetailProvider(widget.existing!.id));
      }
      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Failed to save worker profile: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEdit = widget.existing != null;

    return AlertDialog(
      title: Text(isEdit ? 'Edit Worker Profile' : 'Create Worker Profile'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.red.shade700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                Text(
                  'Skills & Specialization',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: AppSpacing.xs),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final skill in AppConstants.workerSkills)
                      FilterChip(
                        label: Text(skill),
                        selected: _selectedSkills.contains(skill),
                        onSelected: (selected) {
                          setState(() {
                            if (selected) {
                              _selectedSkills.add(skill);
                            } else {
                              _selectedSkills.remove(skill);
                            }
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _expCtrl,
                        label: 'Experience (years)',
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          final n = int.tryParse((v ?? '').trim());
                          if (n == null || n < 0 || n > 80) return '0–80 yrs';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppTextField(
                        controller: _radiusCtrl,
                        label: 'Service Radius (km)',
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          final n = int.tryParse((v ?? '').trim());
                          if (n == null || n < 1 || n > 500) return '1–500 km';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: AppTextField(
                        controller: _wageCtrl,
                        label: 'Expected Wage (₹)',
                        keyboardType: TextInputType.number,
                        validator: (v) => Validators.positiveNumber(
                          v,
                          fieldName: 'Expected wage',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _wageUnit,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Unit'),
                        items: const [
                          DropdownMenuItem(value: 'hour', child: Text('hour')),
                          DropdownMenuItem(value: 'day', child: Text('day')),
                          DropdownMenuItem(value: 'week', child: Text('week')),
                          DropdownMenuItem(
                            value: 'month',
                            child: Text('month'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _wageUnit = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                AppTextField(
                  controller: _locationCtrl,
                  label: 'Service Location (City / Area)',
                  validator: (v) =>
                      Validators.requiredField(v, fieldName: 'Location'),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _latCtrl,
                        label: 'Latitude (optional)',
                        hintText: 'e.g., 18.5204',
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: AppTextField(
                        controller: _lngCtrl,
                        label: 'Longitude (optional)',
                        hintText: 'e.g., 73.8567',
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
                  'Exact coordinates are kept private by PostgreSQL; only rounded ~1.1 km approximate locations are used for public discovery.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Available for hire'),
                  value: _isAvailable,
                  onChanged: (v) => setState(() => _isAvailable = v),
                ),
                AppTextField(
                  controller: _bioCtrl,
                  label: 'Bio / Experience Summary (optional)',
                  maxLines: 3,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        AppButton(
          label: _saving
              ? 'Saving...'
              : (isEdit ? 'Save Changes' : 'Create Profile'),
          variant: AppButtonVariant.accent,
          compact: true,
          onPressed: _saving ? null : _save,
        ),
      ],
    );
  }
}
