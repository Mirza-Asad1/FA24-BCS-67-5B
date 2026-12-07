import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/student.dart';
import '../../../providers/student_provider.dart';

class StudentFormScreen extends StatefulWidget {
  const StudentFormScreen({super.key, this.student});

  final Student? student;

  @override
  State<StudentFormScreen> createState() => _StudentFormScreenState();
}

class _StudentFormScreenState extends State<StudentFormScreen> {
  static const _genders = [
    'Female',
    'Male',
    'Non-binary',
    'Other',
    'Prefer not to say',
  ];

  final _personalForm = GlobalKey<FormState>();
  final _academicForm = GlobalKey<FormState>();
  final _imagePicker = ImagePicker();
  late final _name = TextEditingController(text: widget.student?.name);
  late final _phone = TextEditingController(text: widget.student?.phone);
  late final _email = TextEditingController(text: widget.student?.email);
  late final _address = TextEditingController(text: widget.student?.address);
  late final _roll = TextEditingController(text: widget.student?.rollNo);
  late final _registration = TextEditingController(text: widget.student?.regNo);
  late String? _department = widget.student?.department;
  late String? _gender = widget.student?.gender;
  late int? _semester = widget.student?.semester;
  Uint8List? _photoBytes;
  String? _photoMimeType;
  bool _photoChanged = false;
  bool _removePhoto = false;
  int _step = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _photoBytes = widget.student?.photoBytes;
    _photoMimeType = widget.student?.photoMimeType;
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _phone,
      _email,
      _address,
      _roll,
      _registration,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.student != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(editing ? 'Edit student' : 'Add student'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                child: _StepProgress(currentStep: _step),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: _stepContent(),
                  ),
                ),
              ),
              _FormActions(
                step: _step,
                saving: _saving,
                editing: editing,
                onBack: _step == 0 ? null : () => setState(() => _step--),
                onNext: _saving ? null : _advance,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stepContent() => switch (_step) {
        0 => _personalStep(),
        1 => _academicStep(),
        _ => _reviewStep(),
      };

  Widget _personalStep() {
    return Form(
      key: _personalForm,
      child: ListView(
        key: const PageStorageKey('student-personal-step'),
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          const _StepHeading(
            title: 'Personal details',
            subtitle: 'Start with the student’s contact information.',
            icon: Icons.person_outline_rounded,
          ),
          const SizedBox(height: 22),
          _PhotoPicker(
            photoBytes: _photoBytes,
            onPick: _pickPhoto,
            onRemove: _photoBytes == null
                ? null
                : () => setState(() {
                      _photoBytes = null;
                      _photoMimeType = null;
                      _photoChanged = true;
                      _removePhoto = true;
                    }),
          ),
          const SizedBox(height: 18),
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Full name',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Name is required';
              }
              if (value.trim().length < 3) {
                return 'Enter at least 3 characters';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _gender,
            decoration: const InputDecoration(
              labelText: 'Gender',
              prefixIcon: Icon(Icons.person_2_outlined),
            ),
            items: [
              for (final gender in _genders)
                DropdownMenuItem(value: gender, child: Text(gender)),
            ],
            onChanged: (value) => setState(() => _gender = value),
            validator: (value) => value == null ? 'Select a gender' : null,
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-]')),
            ],
            decoration: const InputDecoration(
              labelText: 'Phone number',
              hintText: '03001234567',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            validator: (value) {
              final digits = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
              return digits.length < 10 || digits.length > 13
                  ? 'Enter a valid phone number'
                  : null;
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email (optional)',
              prefixIcon: Icon(Icons.alternate_email),
            ),
            validator: (value) {
              final email = value?.trim() ?? '';
              if (email.isEmpty ||
                  RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
                return null;
              }
              return 'Enter a valid email address';
            },
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _address,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Address (optional)',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.home_outlined),
            ),
          ),
        ],
      ),
    );
  }

  Widget _academicStep() {
    return Form(
      key: _academicForm,
      child: ListView(
        key: const PageStorageKey('student-academic-step'),
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        children: [
          const _StepHeading(
            title: 'Academic details',
            subtitle: 'Add identifiers and current study information.',
            icon: Icons.school_outlined,
          ),
          const SizedBox(height: 22),
          TextFormField(
            controller: _roll,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Roll number',
              hintText: 'FA24-BCS-067',
              prefixIcon: Icon(Icons.badge_outlined),
            ),
            validator: _requiredValidator('Roll number'),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _registration,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Registration number',
              prefixIcon: Icon(Icons.confirmation_number_outlined),
            ),
            validator: _requiredValidator('Registration number'),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _department,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Department',
              prefixIcon: Icon(Icons.apartment_outlined),
            ),
            items: [
              for (final department in AppConfig.departments)
                DropdownMenuItem(
                  value: department,
                  child: Text(department),
                ),
            ],
            onChanged: (value) => setState(() => _department = value),
            validator: (value) => value == null ? 'Select a department' : null,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<int>(
            initialValue: _semester,
            decoration: const InputDecoration(
              labelText: 'Semester',
              prefixIcon: Icon(Icons.timeline_outlined),
            ),
            items: [
              for (var semester = 1; semester <= 8; semester++)
                DropdownMenuItem(
                  value: semester,
                  child: Text('Semester $semester'),
                ),
            ],
            onChanged: (value) => setState(() => _semester = value),
            validator: (value) => value == null ? 'Select a semester' : null,
          ),
          const SizedBox(height: 14),
          Text(
            'Existing roll and registration numbers are checked when you save.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }

  Widget _reviewStep() {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        const _StepHeading(
          title: 'Review and save',
          subtitle: 'Make sure everything looks right before saving.',
          icon: Icons.fact_check_outlined,
        ),
        const SizedBox(height: 22),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                _ReviewRow(label: 'Name', value: _name.text),
                _ReviewRow(label: 'Gender', value: _gender ?? '—'),
                _ReviewRow(label: 'Phone', value: _phone.text),
                _ReviewRow(
                    label: 'Email',
                    value: _email.text.isEmpty ? '—' : _email.text),
                _ReviewRow(
                    label: 'Address',
                    value: _address.text.isEmpty ? '—' : _address.text),
                const Divider(height: 28),
                _ReviewRow(label: 'Roll number', value: _roll.text),
                _ReviewRow(label: 'Registration', value: _registration.text),
                _ReviewRow(label: 'Department', value: _department ?? '—'),
                _ReviewRow(
                    label: 'Semester',
                    value: _semester == null ? '—' : 'Semester $_semester'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer.withValues(alpha: .6),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.cloud_upload_outlined,
                  color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Your changes are saved on this device first and sync when online.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String? Function(String?) _requiredValidator(String label) => (value) =>
      value == null || value.trim().isEmpty ? '$label is required' : null;

  Future<void> _advance() async {
    if (_step < 2) {
      final valid = switch (_step) {
        0 => _personalForm.currentState?.validate() ?? false,
        1 => _academicForm.currentState?.validate() ?? false,
        _ => true,
      };
      if (valid) setState(() => _step++);
      return;
    }
    await _save();
  }

  Future<void> _save() async {
    final department = _department;
    final semester = _semester;
    if (department == null || semester == null) return;

    setState(() => _saving = true);
    final provider = context.read<StudentProvider>();
    final error = await provider.save(
      existing: widget.student,
      name: _name.text.trim(),
      rollNo: _roll.text.trim().toUpperCase(),
      regNo: _registration.text.trim().toUpperCase(),
      phone: _phone.text.trim(),
      email: _email.text.trim(),
      department: department,
      semester: semester,
      address: _address.text.trim(),
      gender: _gender,
      photoBytes: _photoChanged && !_removePhoto ? _photoBytes : null,
      photoMimeType: _photoMimeType,
      removePhoto: _removePhoto,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text(error)),
            ],
          ),
          backgroundColor: AppTheme.failed,
        ),
      );
      return;
    }

    HapticFeedback.mediumImpact();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          widget.student == null
              ? 'Student saved locally — syncing when online.'
              : 'Student updated locally — syncing when online.',
        ),
      ),
    );
  }

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final file = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 3 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose an image smaller than 3 MB.')),
        );
        return;
      }
      setState(() {
        _photoBytes = bytes;
        _photoMimeType = file.mimeType ?? _mimeTypeFromName(file.name);
        _photoChanged = true;
        _removePhoto = false;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not select the photo: ${error.message}')),
      );
    }
  }

  String _mimeTypeFromName(String name) =>
      name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
}

class _PhotoPicker extends StatelessWidget {
  const _PhotoPicker({
    required this.photoBytes,
    required this.onPick,
    required this.onRemove,
  });

  final Uint8List? photoBytes;
  final VoidCallback onPick;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 68,
              height: 68,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.colorScheme.primaryContainer,
              ),
              child: photoBytes == null
                  ? Icon(
                      Icons.person_outline_rounded,
                      size: 34,
                      color: theme.colorScheme.primary,
                    )
                  : Image.memory(
                      photoBytes!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(
                        Icons.broken_image_outlined,
                        color: theme.colorScheme.primary,
                      ),
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    photoBytes == null ? 'Student photo' : 'Photo selected',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Optional · stored privately and synced when online',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (onRemove != null)
              IconButton(
                tooltip: 'Remove photo',
                onPressed: onRemove,
                icon: const Icon(Icons.close),
              ),
            IconButton.filledTonal(
              tooltip: photoBytes == null ? 'Add photo' : 'Change photo',
              onPressed: onPick,
              icon: Icon(photoBytes == null ? Icons.add_a_photo : Icons.edit),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.currentStep});

  final int currentStep;

  @override
  Widget build(BuildContext context) {
    const labels = ['Personal', 'Academic', 'Review'];
    final theme = Theme.of(context);
    return Column(
      children: [
        LinearProgressIndicator(
          value: (currentStep + 1) / labels.length,
          minHeight: 5,
          borderRadius: BorderRadius.circular(10),
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var index = 0; index < labels.length; index++) ...[
              if (index > 0) const Spacer(),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 25,
                    height: 25,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: index <= currentStep
                          ? theme.colorScheme.primary
                          : theme.colorScheme.surfaceContainerHighest,
                    ),
                    child: Center(
                      child: index < currentStep
                          ? const Icon(Icons.check,
                              size: 15, color: Colors.white)
                          : Text(
                              '${index + 1}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: index == currentStep
                                    ? Colors.white
                                    : theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    labels[index],
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: index <= currentStep
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: index == currentStep
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _StepHeading extends StatelessWidget {
  const _StepHeading({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Icon(icon, color: theme.colorScheme.primary),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 125,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _FormActions extends StatelessWidget {
  const _FormActions({
    required this.step,
    required this.saving,
    required this.editing,
    required this.onBack,
    required this.onNext,
  });

  final int step;
  final bool saving;
  final bool editing;
  final VoidCallback? onBack;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 18),
        child: Row(
          children: [
            if (onBack != null)
              Expanded(
                child: OutlinedButton(
                  onPressed: onBack,
                  child: const Text('Back'),
                ),
              ),
            if (onBack != null) const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: onNext,
                icon: saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        step == 2 ? Icons.check_rounded : Icons.arrow_forward),
                label: Text(
                  saving
                      ? 'Saving…'
                      : step == 2
                          ? editing
                              ? 'Update student'
                              : 'Save student'
                          : step == 1
                              ? 'Review'
                              : 'Continue',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
