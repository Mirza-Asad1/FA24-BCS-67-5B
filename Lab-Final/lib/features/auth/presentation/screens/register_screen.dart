import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/service_categories.dart';
import '../../../../core/errors/app_failure.dart';
import '../../../../core/theme/fixmate_theme.dart';
import '../../../../core/utils/pk_phone.dart';
import '../../../../core/theme/fixmate_tokens.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../../shared/current_location_button.dart';
import '../../../../data/auth/account_service.dart';
import '../../../../domain/entities/entities.dart';
import '../../../../domain/enums/domain_enums.dart';

/// Customer and Service Provider registration matching Brief §3 exactly.
/// CNIC, certificates, and mandatory portfolio are NOT onboarding requirements.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  UserRole _selectedRole = UserRole.customer;
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _phoneAgainCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _cityCtrl = TextEditingController(text: 'Lahore');
  final _addressCtrl = TextEditingController();

  // Provider-only required fields
  ServiceCategoryId _categoryId = ServiceCategoryId.electrician;
  final _skillsCtrl = TextEditingController(text: 'Wiring, Breaker Panel');
  final _expCtrl = TextEditingController(text: '5');
  final _descCtrl = TextEditingController();
  final _startChargeCtrl = TextEditingController(text: '800');
  final _visitFeeCtrl = TextEditingController(text: '500');
  String? _error;
  bool _busy = false;

  /// Set when the user arrived with a new Google account.
  GoogleProfile? _google;

  @override
  void initState() {
    super.initState();
    _google = ref.read(accountServiceProvider).pendingGoogleProfile;
    if (_google case final google?) {
      _nameCtrl.text = google.name;
      _emailCtrl.text = google.email;
    }
  }

  /// Fills in a new Google account, or opens the app for a known one.
  Future<void> _continueWithGoogle() async {
    if (_busy) return;
    setState(() {
      _error = null;
      _busy = true;
    });
    final accounts = ref.read(accountServiceProvider);
    final res = await accounts.signInWithGoogle();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = res.failure?.message;
      if (res.isOk && res.value == null) {
        _google = accounts.pendingGoogleProfile;
        _nameCtrl.text = _google?.name ?? '';
        _emailCtrl.text = _google?.email ?? '';
      }
    });
    if (res.value != null) context.go('/verify');
  }

  Future<void> _useAnotherAccount() async {
    await ref.read(accountServiceProvider).signOut();
    if (mounted) context.go('/login');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _phoneAgainCtrl.dispose();
    _passwordCtrl.dispose();
    _cityCtrl.dispose();
    _addressCtrl.dispose();
    _skillsCtrl.dispose();
    _expCtrl.dispose();
    _descCtrl.dispose();
    _startChargeCtrl.dispose();
    _visitFeeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _error = null;
      _busy = true;
    });
    final accounts = ref.read(accountServiceProvider);
    final res = await _register(accounts);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = res.failure?.message;
    });
    if (res.isOk) context.go('/verify');
  }

  Future<ActionResult<AppUser>> _register(AccountService accounts) {

    if (_selectedRole == UserRole.customer) {
      return accounts.registerCustomer(
        fullName: _nameCtrl.text,
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
        phone: _phoneCtrl.text,
        city: _cityCtrl.text,
        address: _addressCtrl.text,
      );
    } else {
      final skills = _skillsCtrl.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      return accounts.registerProvider(
        fullName: _nameCtrl.text,
        email: _emailCtrl.text,
        password: _passwordCtrl.text,
        phone: _phoneCtrl.text,
        city: _cityCtrl.text,
        address: _addressCtrl.text,
        categoryId: _categoryId,
        skills: skills,
        experienceYears: int.tryParse(_expCtrl.text.trim()) ?? 0,
        description: _descCtrl.text,
        startingChargePkr: int.tryParse(_startChargeCtrl.text.trim()) ?? 0,
        visitFeePkr: int.tryParse(_visitFeeCtrl.text.trim()) ?? 0,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;

    return Scaffold(
      body: FixMateAmbientBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(
                padding: const EdgeInsets.all(FixMateSpacing.xl),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FixMateCircleIconButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      tooltip: 'Back',
                      onPressed: () =>
                          context.canPop() ? context.pop() : context.go('/'),
                    ),
                  ),
                  const SizedBox(height: FixMateSpacing.md),
                  Text(
                    'Create Your Account',
                    style: context.textTheme.headlineMedium?.copyWith(
                      color: colors.secondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'One account uses one active role across FixMate.',
                    style: context.textTheme.bodySmall,
                  ),
                  if (_google case final google?) ...[
                    const SizedBox(height: FixMateSpacing.md),
                    FixMateDisclaimerBanner(
                      icon: Icons.verified_user_outlined,
                      title: 'Signed in with Google',
                      message:
                          '${google.email}\nChoose your role and add your details to finish.',
                      tone: FixMateBannerTone.info,
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _busy ? null : _useAnotherAccount,
                        child: const Text('Use another account'),
                      ),
                    ),
                  ],
                  if (_google == null &&
                      ref.watch(accountServiceProvider).googleSignInAvailable) ...[
                    const SizedBox(height: FixMateSpacing.lg),
                    FixMateButton(
                      key: const Key('googleRegisterButton'),
                      label: 'Continue with Google',
                      variant: FixMateButtonVariant.secondary,
                      size: FixMateButtonSize.lg,
                      expanded: true,
                      onPressed: _busy ? null : _continueWithGoogle,
                    ),
                    const SizedBox(height: FixMateSpacing.sm),
                    Text(
                      'No email link needed. Or fill in the form below.',
                      textAlign: TextAlign.center,
                      style: context.textTheme.bodySmall,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: FixMateSpacing.md),
                      FixMateDisclaimerBanner(
                        icon: Icons.error_outline_rounded,
                        title: 'Could Not Continue',
                        message: _error!,
                        tone: FixMateBannerTone.error,
                      ),
                    ],
                  ],
                  const SizedBox(height: FixMateSpacing.lg),

                  // Role picker
                  Row(
                    children: [
                      Expanded(
                        child: _RoleToggleTile(
                          title: 'Customer',
                          subtitle: 'Book services',
                          icon: Icons.person_outline_rounded,
                          selected: _selectedRole == UserRole.customer,
                          onTap: () =>
                              setState(() => _selectedRole = UserRole.customer),
                        ),
                      ),
                      const SizedBox(width: FixMateSpacing.md),
                      Expanded(
                        child: _RoleToggleTile(
                          title: 'Service Provider',
                          subtitle: 'Offer services',
                          icon: Icons.engineering_outlined,
                          selected: _selectedRole == UserRole.provider,
                          onTap: () =>
                              setState(() => _selectedRole = UserRole.provider),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: FixMateSpacing.lg),

                  FixMateCard(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FixMateTextField(
                            label: 'Full Name',
                            hintText: 'e.g. Bilal Ahmed',
                            controller: _nameCtrl,
                            prefixIcon: Icons.person_outline_rounded,
                            validator: (v) => v == null || v.trim().length < 2
                                ? 'Enter your full name.'
                                : null,
                          ),
                          const SizedBox(height: FixMateSpacing.md),
                          FixMateTextField(
                            label: 'Email Address',
                            hintText: 'you@example.com',
                            controller: _emailCtrl,
                            readOnly: _google != null,
                            keyboardType: TextInputType.emailAddress,
                            prefixIcon: Icons.email_outlined,
                            validator: (v) =>
                                v == null || !v.contains('@') || !v.contains('.')
                                    ? 'Enter a valid email.'
                                    : null,
                          ),
                          const SizedBox(height: FixMateSpacing.md),
                          FixMateTextField(
                            label: 'Mobile Number (Pakistan)',
                            hintText: '03XXXXXXXXX',
                            helperText:
                                'Your own number, used for bookings.',
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            inputFormatters: const [PkPhoneFormatter()],
                            prefixIcon: Icons.phone_outlined,
                            validator: phoneProblem,
                          ),
                          const SizedBox(height: FixMateSpacing.md),
                          FixMateTextField(
                            label: 'Repeat Mobile Number',
                            hintText: '03XXXXXXXXX',
                            controller: _phoneAgainCtrl,
                            keyboardType: TextInputType.phone,
                            inputFormatters: const [PkPhoneFormatter()],
                            prefixIcon: Icons.phone_outlined,
                            validator: (v) => v != _phoneCtrl.text
                                ? 'The two numbers are not the same.'
                                : null,
                          ),
                          const SizedBox(height: FixMateSpacing.md),
                          if (_google == null) ...[
                          FixMateTextField(
                            label: 'Password',
                            hintText: 'Minimum 6 characters',
                            controller: _passwordCtrl,
                            obscureText: true,
                            prefixIcon: Icons.lock_outline_rounded,
                            validator: (v) => v == null || v.length < 6
                                ? 'At least 6 characters.'
                                : null,
                          ),
                          const SizedBox(height: FixMateSpacing.md),
                          ],
                          CurrentLocationButton(
                            onFound: (place) {
                              if (place.city.isNotEmpty) {
                                _cityCtrl.text = place.city;
                              }
                              if (place.address.isNotEmpty) {
                                _addressCtrl.text = place.address;
                              }
                            },
                          ),
                          const SizedBox(height: FixMateSpacing.md),
                          FixMateTextField(
                            label: 'City',
                            controller: _cityCtrl,
                            prefixIcon: Icons.location_city_outlined,
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Enter your city.'
                                : null,
                          ),
                          const SizedBox(height: FixMateSpacing.md),
                          FixMateTextField(
                            label: 'Complete Address',
                            hintText: 'House, Street, Area/Sector',
                            controller: _addressCtrl,
                            prefixIcon: Icons.location_on_outlined,
                            validator: (v) => v == null || v.trim().length < 6
                                ? 'Enter your complete address.'
                                : null,
                          ),
                          if (_selectedRole == UserRole.provider) ...[
                            const Divider(height: 30),
                            Text(
                              'Professional Profile',
                              style: context.textTheme.titleMedium?.copyWith(
                                color: colors.secondary,
                              ),
                            ),
                            const SizedBox(height: FixMateSpacing.xs),
                            Text(
                              'CNIC upload, certificates, and mandatory portfolio are not required for onboarding. Account activates after email verification.',
                              style: context.textTheme.labelSmall,
                            ),
                            const SizedBox(height: FixMateSpacing.md),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: FixMateCategories.initialFour
                                  .map(
                                    (c) => FixMateFilterChip(
                                      label: c.label,
                                      icon: c.icon,
                                      selected: _categoryId == c.id,
                                      onTap: () =>
                                          setState(() => _categoryId = c.id),
                                    ),
                                  )
                                  .toList(),
                            ),
                            const SizedBox(height: FixMateSpacing.md),
                            FixMateTextField(
                              label: 'Skills / Specializations (comma-separated)',
                              controller: _skillsCtrl,
                              validator: (v) => v == null || v.trim().isEmpty
                                  ? 'List at least one skill.'
                                  : null,
                            ),
                            const SizedBox(height: FixMateSpacing.md),
                            Row(
                              children: [
                                Expanded(
                                  child: FixMateTextField(
                                    label: 'Years Experience',
                                    controller: _expCtrl,
                                    keyboardType: TextInputType.number,
                                    validator: (v) => int.tryParse(v ?? '') == null
                                        ? 'Number'
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: FixMateSpacing.sm),
                                Expanded(
                                  child: FixMateTextField(
                                    label: 'Starting (Rs.)',
                                    controller: _startChargeCtrl,
                                    keyboardType: TextInputType.number,
                                    validator: (v) =>
                                        (int.tryParse(v ?? '') ?? 0) <= 0
                                            ? '> 0'
                                            : null,
                                  ),
                                ),
                                const SizedBox(width: FixMateSpacing.sm),
                                Expanded(
                                  child: FixMateTextField(
                                    label: 'Visit Fee (Rs.)',
                                    controller: _visitFeeCtrl,
                                    keyboardType: TextInputType.number,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: FixMateSpacing.md),
                            FixMateTextField(
                              label: 'Professional Description',
                              hintText: 'Summarize your experience and work standards',
                              controller: _descCtrl,
                              maxLines: 3,
                              validator: (v) => v == null || v.trim().length < 10
                                  ? 'Enter at least 10 characters.'
                                  : null,
                            ),
                          ],
                          if (_error != null) ...[
                            const SizedBox(height: FixMateSpacing.md),
                            FixMateDisclaimerBanner(
                              icon: Icons.error_outline_rounded,
                              title: 'Could Not Register',
                              message: _error!,
                              tone: FixMateBannerTone.error,
                            ),
                          ],
                          const SizedBox(height: FixMateSpacing.xl),
                          FixMateButton(
                            label: 'Continue to Verification',
                            expanded: true,
                            size: FixMateButtonSize.lg,
                            trailingIcon: Icons.arrow_forward_rounded,
                            isLoading: _busy,
                            onPressed: _submit,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleToggleTile extends StatelessWidget {
  const _RoleToggleTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.fmColors;
    return FixMateCard(
      onTap: onTap,
      color: selected ? colors.primarySoft : colors.surface,
      borderColor: selected ? colors.primary : colors.border,
      padding: const EdgeInsets.all(FixMateSpacing.md),
      child: Row(
        children: [
          Icon(icon, color: selected ? colors.primary : colors.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.titleSmall?.copyWith(
                    color: selected ? colors.primary : colors.textPrimary,
                  ),
                ),
                Text(subtitle, style: context.textTheme.labelSmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
