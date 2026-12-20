import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:shilphub/core/constants/app_constants.dart';
import 'package:shilphub/core/constants/app_enums.dart';
import 'package:shilphub/core/errors/app_exception.dart';
import 'package:shilphub/core/responsive/responsive_builder.dart';
import 'package:shilphub/core/routing/route_names.dart';
import 'package:shilphub/core/theme/app_spacing.dart';
import 'package:shilphub/core/utils/formatters.dart';
import 'package:shilphub/core/utils/validators.dart';
import 'package:shilphub/core/widgets/app_button.dart';
import 'package:shilphub/core/widgets/app_card.dart';
import 'package:shilphub/core/widgets/app_text_field.dart';
import 'package:shilphub/core/widgets/marketplace_ui.dart';
import 'package:shilphub/models/job_model.dart';
import 'package:shilphub/providers/app_providers.dart';
import 'package:shilphub/providers/auth_provider.dart';

/// Shared validated Post / Edit Job form for both Web and Android.
class PostJobScreen extends ConsumerStatefulWidget {
  const PostJobScreen({super.key, this.editJobId});

  final String? editJobId;

  @override
  ConsumerState<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends ConsumerState<PostJobScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _salaryController = TextEditingController();
  final _locationController = TextEditingController();
  final _workersController = TextEditingController(text: '2');
  final _durationController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();

  final Set<String> _selectedSkills = {AppConstants.workerSkills.first};
  String _salaryUnit = 'day';
  DateTime _startDate = DateTime.now().add(const Duration(days: 7));
  JobStatus _jobStatus = JobStatus.open;
  JobModel? _loadedExisting;
  bool _loadingExisting = false;
  bool _submitting = false;
  String? _statusMessage;
  bool _isError = false;

  bool get _isEditing =>
      widget.editJobId != null && widget.editJobId!.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      Future.microtask(_loadExistingJob);
    }
  }

  Future<void> _loadExistingJob() async {
    setState(() => _loadingExisting = true);
    try {
      final job = await ref
          .read(jobRepositoryProvider)
          .getJobById(widget.editJobId!);
      if (!mounted) return;
      if (job != null) {
        _loadedExisting = job;
        _titleController.text = job.title;
        _descriptionController.text = job.description;
        _salaryController.text = job.salary.toStringAsFixed(0);
        _locationController.text = job.location;
        _workersController.text = job.workersRequired.toString();
        _durationController.text = job.duration;
        _selectedSkills
          ..clear()
          ..addAll(job.requiredSkills);
        _salaryUnit = job.salaryUnit;
        _startDate = job.startDate;
        _jobStatus = job.status;
        if (job.latitude != null) {
          _latController.text = job.latitude!.toString();
        }
        if (job.longitude != null) {
          _lngController.text = job.longitude!.toString();
        }
      } else {
        _statusMessage = 'Could not find job "${widget.editJobId}".';
        _isError = true;
      }
    } catch (e) {
      if (mounted) {
        _statusMessage = 'Failed to load job: $e';
        _isError = true;
      }
    } finally {
      if (mounted) setState(() => _loadingExisting = false);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _salaryController.dispose();
    _locationController.dispose();
    _workersController.dispose();
    _durationController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (picked != null && mounted) {
      setState(() => _startDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_selectedSkills.isEmpty) {
      setState(() {
        _statusMessage = 'Select at least one required skill.';
        _isError = true;
      });
      return;
    }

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

    final isLive = ref.read(isWorkersJobsLiveProvider);
    final authProfile = ref.read(authenticatedProfileProvider);
    if (isLive &&
        (authProfile == null ||
            (!authProfile.hasRole(UserRole.contractor) &&
                !authProfile.isActiveSuperAdmin) ||
            !authProfile.isActive)) {
      setState(() {
        _statusMessage =
            'Sign in with an active Contractor account to post or edit jobs.';
        _isError = true;
      });
      return;
    }

    final draft = JobModel(
      id: _loadedExisting?.id ?? 'draft',
      contractorId:
          _loadedExisting?.contractorId ??
          (authProfile?.id ?? ref.read(currentProfileProvider).id),
      contractorName:
          authProfile?.fullName ?? ref.read(currentProfileProvider).fullName,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      requiredSkills: _selectedSkills.toList(),
      salary: double.parse(_salaryController.text.trim()),
      salaryUnit: _salaryUnit,
      location: _locationController.text.trim(),
      workersRequired: int.parse(_workersController.text.trim()),
      startDate: _startDate,
      duration: _durationController.text.trim(),
      status: _jobStatus,
      createdAt: _loadedExisting?.createdAt ?? DateTime.now(),
      latitude: lat,
      longitude: lng,
    );

    setState(() {
      _submitting = true;
      _statusMessage = null;
      _isError = false;
    });

    try {
      final repo = ref.read(jobRepositoryProvider);
      final saved = _isEditing
          ? await repo.updateJob(draft)
          : await repo.createJob(draft);
      ref.invalidate(jobsProvider);
      ref.invalidate(jobDetailProvider(saved.id));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? 'Job updated successfully.'
                : 'Job posted to ShilpHub successfully.',
          ),
        ),
      );
      context.go(RoutePaths.jobDetail(saved.id));
    } on BackendNotConnectedException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _statusMessage = 'Form validation passed. ${e.message}';
        _isError = false;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _statusMessage = e.message;
        _isError = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _statusMessage = 'Unable to save job: $e';
        _isError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLive = ref.watch(isWorkersJobsLiveProvider);

    return SingleChildScrollView(
      child: ContentContainer(
        maxWidth: AppConstants.maxFormWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextButton.icon(
              onPressed: () => context.go(RoutePaths.jobs),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('Back to Jobs'),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              _isEditing ? 'Edit Job' : 'Post a Job',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (!isLive) ...[
              const DemoDataBanner(
                message: 'Shared form validation is active. Submission writes to Supabase when running with config/env.staging.json.',
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (_loadingExisting)
              const AppCard(
                padding: EdgeInsets.all(AppSpacing.xl),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              AppCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        controller: _titleController,
                        label: 'Job Title',
                        hintText: 'e.g., RCC Slab Bar Bending Crew',
                        validator: (v) =>
                            Validators.requiredField(v, fieldName: 'Job title'),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Required Skills',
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
                            flex: 2,
                            child: AppTextField(
                              controller: _salaryController,
                              label: 'Salary (₹)',
                              hintText: 'e.g., 1100',
                              keyboardType: TextInputType.number,
                              validator: (v) => Validators.positiveNumber(
                                v,
                                fieldName: 'Salary',
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _salaryUnit,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Unit',
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'hour',
                                  child: Text('hour'),
                                ),
                                DropdownMenuItem(
                                  value: 'day',
                                  child: Text('day'),
                                ),
                                DropdownMenuItem(
                                  value: 'week',
                                  child: Text('week'),
                                ),
                                DropdownMenuItem(
                                  value: 'month',
                                  child: Text('month'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _salaryUnit = v);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: AppTextField(
                              controller: _workersController,
                              label: 'Workers Required',
                              keyboardType: TextInputType.number,
                              validator: (v) => Validators.positiveInt(
                                v,
                                fieldName: 'Workers required',
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppTextField(
                              controller: _durationController,
                              label: 'Duration',
                              hintText: 'e.g., 3 weeks',
                              validator: (v) => Validators.requiredField(
                                v,
                                fieldName: 'Duration',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _pickStartDate,
                              icon: const Icon(
                                Icons.calendar_today_outlined,
                                size: 16,
                              ),
                              label: Text(
                                'Start: ${Formatters.date(_startDate)}',
                              ),
                            ),
                          ),
                          if (_isEditing) ...[
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: DropdownButtonFormField<JobStatus>(
                                initialValue: _jobStatus,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'Job Status',
                                ),
                                items: [
                                  for (final st in JobStatus.values)
                                    DropdownMenuItem(
                                      value: st,
                                      child: Text(st.label),
                                    ),
                                ],
                                onChanged: (v) {
                                  if (v != null) setState(() => _jobStatus = v);
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        controller: _locationController,
                        label: 'Job Location',
                        hintText: 'e.g., Baner, Pune',
                        validator: (v) =>
                            Validators.requiredField(v, fieldName: 'Location'),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: AppTextField(
                              controller: _latController,
                              label: 'Site Latitude (optional)',
                              hintText: 'e.g., 18.5590',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                    signed: true,
                                  ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppTextField(
                              controller: _lngController,
                              label: 'Site Longitude (optional)',
                              hintText: 'e.g., 73.7868',
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                    signed: true,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Exact coordinates are kept private by PostgreSQL; only ~1.1 km approximate locations are exposed for nearby job search.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppTextField(
                        controller: _descriptionController,
                        label: 'Job Description',
                        hintText:
                            'Describe scope of work, safety, and site details.',
                        maxLines: 3,
                        validator: (v) => Validators.requiredField(
                          v,
                          fieldName: 'Description',
                        ),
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
                            ? 'Saving...'
                            : (isLive
                                  ? (_isEditing ? 'Save Changes' : 'Post Job')
                                  : 'Validate & Preview Submission'),
                        variant: AppButtonVariant.accent,
                        isExpanded: true,
                        onPressed: _submitting ? null : _submit,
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
