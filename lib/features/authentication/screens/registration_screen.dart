import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:civic_voice/widgets/validation_attention.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/authentication/widgets/auth_presentation.dart';
import 'package:civic_voice/widgets/busy_indicator.dart';
import '../../../services/api_client.dart' show signupsPausedMessage;
import '../../../services/auth_failure_message.dart' show AuthFailureNotice;
import '../../../services/screen_privacy_service.dart';

/// The full Privacy Notice on the public site, outside the web app (Franz,
/// Dec 21). Override with --dart-define=PRIVACY_NOTICE_URL=... if it moves.
const privacyNoticeUrl = String.fromEnvironment(
  'PRIVACY_NOTICE_URL',
  defaultValue: 'https://civicvoice.eraaxis.com/privacy',
);

/// Opens the Privacy Notice in an in-app browser tab (Chrome Custom Tabs on
/// Android, SFSafariViewController on iPhone), so people stay in CivicVoice
/// and there's one copy of the text: the public page (Franz, Dec 22).
Future<bool> openPrivacyNotice() =>
    launchUrl(Uri.parse(privacyNoticeUrl), mode: LaunchMode.inAppBrowserView);

/// The short Privacy & Data Use overview shown at sign-up.
const privacyPoints = <(String, String)>[
  (
    'Your account',
    'Your phone number signs you in and keeps your account secure.',
  ),
  (
    'Your reports',
    'The location, photos and details you send go to the civic teams for its area. Others can see its title and progress, and its first photo once a review starts. They never see who sent it.',
  ),
  (
    'Photo details',
    'Photos can hold where and when they were taken. We use that to check the report, then remove it from the photo we store.',
  ),
  (
    'Your location',
    'Read only when you allow it: to place a report, once when you send it, and to show nearby reports while Nearby Reports is on.',
  ),
  (
    'Duplicate check',
    'When you file, we look for the same issue near the pin you placed. It uses the pin, not your location, and never shows who sent the other report.',
  ),
  (
    'AI helper',
    'Gideon, powered by Google Gemini, reads the title and description you type and suggests a category. People make the decisions.',
  ),
  (
    'On this device',
    'Drafts, photos, permission choices and guest reports are kept here so nothing is lost. Guest reports made on this phone link to your account when you register.',
  ),
  (
    'Never sold',
    "We don't sell your information or share it with unrelated organizations.",
  ),
  (
    'Your choice',
    'Change location, camera, photo and notification access any time in your device settings.',
  ),
];

/// Approved states for AUTH-004 Registration Screen.
enum RegistrationViewState {
  ready,
  disabled,
  phoneAlreadyRegistered,
  passwordMismatch,
  offline,
  loading,
  validationError,
  weakPassword,
  success,
  error,

  /// New sign-ups are paused by a Super Admin. Only the form closes.
  paused,
}

/// AUTH-004 — CivicVoice Citizen Registration Screen.
class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({
    super.key,
    this.state = RegistrationViewState.ready,
    this.errorMessage,
    this.codeNotice,
    this.onBack,
    this.onCreateAccount,
    this.onLogin,
  });

  final RegistrationViewState state;
  final String? errorMessage;

  /// Why no code was sent, shown in place of the registration error.
  final AuthFailureNotice? codeNotice;
  final VoidCallback? onBack;
  final void Function(String fullName, String phone, String password)?
  onCreateAccount;
  final VoidCallback? onLogin;

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen>
    with SecureScreenMixin {
  final _formKey = GlobalKey<FormState>();
  final _statusPanelKey = GlobalKey();

  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _hidePassword = true;
  bool _hideConfirmPassword = true;
  bool _acceptedPolicy = false;

  bool get _isLoading => widget.state == RegistrationViewState.loading;

  bool get _isDisabled =>
      widget.state == RegistrationViewState.disabled ||
      widget.state == RegistrationViewState.paused ||
      widget.state == RegistrationViewState.offline ||
      _isLoading;

  bool get _showValidationErrors =>
      widget.state == RegistrationViewState.validationError;

  bool get _showPhoneError =>
      widget.state == RegistrationViewState.phoneAlreadyRegistered;

  bool get _showPasswordMismatch =>
      widget.state == RegistrationViewState.passwordMismatch;

  bool get _showWeakPassword =>
      widget.state == RegistrationViewState.weakPassword;

  bool get _showStatusPanel => _hasStatusPanel(widget.state);

  static bool _hasStatusPanel(RegistrationViewState state) =>
      state == RegistrationViewState.phoneAlreadyRegistered ||
      state == RegistrationViewState.passwordMismatch ||
      state == RegistrationViewState.offline ||
      state == RegistrationViewState.weakPassword ||
      state == RegistrationViewState.success ||
      state == RegistrationViewState.paused ||
      state == RegistrationViewState.error;

  @override
  void initState() {
    super.initState();
    if (_showStatusPanel) {
      _scheduleStatusPanelReveal();
    }
  }

  @override
  void didUpdateWidget(covariant RegistrationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final statusPanelAppeared =
        !_hasStatusPanel(oldWidget.state) && _showStatusPanel;
    final statusStateChanged =
        _showStatusPanel && oldWidget.state != widget.state;
    final errorMessageChanged =
        widget.state == RegistrationViewState.error &&
        oldWidget.errorMessage != widget.errorMessage;

    if (statusPanelAppeared || statusStateChanged || errorMessageChanged) {
      _scheduleStatusPanelReveal();
    }
  }

  void _scheduleStatusPanelReveal() {
    final scheduledState = widget.state;
    final scheduledErrorMessage = widget.errorMessage;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          widget.state != scheduledState ||
          (scheduledState == RegistrationViewState.error &&
              widget.errorMessage != scheduledErrorMessage)) {
        return;
      }

      final statusPanelContext = _statusPanelKey.currentContext;
      if (statusPanelContext == null) {
        return;
      }

      // ensureVisible's default leading-edge alignment keeps the alert above
      // the overlaid keyboard while the scroll view's inset padding supplies
      // enough trailing extent to reach it.
      await Scrollable.ensureVisible(
        statusPanelContext,
        duration: AppMotion.duration(context, AppMotionDuration.moderate),
        curve: AppMotionCurve.standard,
      );
    });
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _submitForm() {
    if (_isDisabled) {
      return;
    }

    final formIsValid = ValidationAttention.validate(_formKey);

    if (!_acceptedPolicy) {
      setState(() {});
      return;
    }

    if (formIsValid) {
      widget.onCreateAccount?.call(
        _fullNameController.text.trim(),
        _phoneController.text.trim(),
        _passwordController.text,
      );
    }
  }

  Future<void> _showPrivacyPolicy() async {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    await showDialog<void>(
      context: context,
      animationStyle: AppMotion.dialogAnimation(context),
      builder: (context) => AlertDialog(
        // Opaque, not the theme's glass default: a scrolling list of points
        // is long-form content, which §19.10 keeps off glass.
        backgroundColor: theme.colorScheme.surface,
        title: const Text('Privacy & Data Use'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'How Civic Voice uses your information, in short.',
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final (index, point) in privacyPoints.indexed) ...[
                  if (index > 0) const Divider(height: AppSpacing.md),
                  Text(point.$1, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    point.$2,
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          if (privacyNoticeUrl.isNotEmpty)
            PressScale(
              child: TextButton(
                onPressed: openPrivacyNotice,
                child: const Text('Read the full Privacy Notice'),
              ),
            ),
          PressScale(
            child: TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AuthScreenLayout(
      onBack: widget.onBack,
      title: 'Create Account',
      supportingText:
          'Create your Citizen account to report and track civic issues.',
      showIllustrationHero: true,
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _FieldLabel(text: 'Full Name'),

            const SizedBox(height: AppSpacing.sm),

            TextFormField(
              controller: _fullNameController,
              enabled: !_isDisabled,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              decoration: authInputDecoration(
                context,
                hintText: 'Genny Amadapah',
                prefixIcon: AppIcons.profile,
                errorText: _showValidationErrors
                    ? 'Full name is required.'
                    : null,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter your full name.';
                }

                return null;
              },
            ),

            const SizedBox(height: AppSpacing.md),

            const _FieldLabel(text: 'Phone Number'),

            const SizedBox(height: AppSpacing.sm),

            TextFormField(
              controller: _phoneController,
              enabled: !_isDisabled,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.telephoneNumber],
              decoration: authInputDecoration(
                context,
                hintText: '024 000 0000',
                prefixIcon: AppIcons.phone,
                errorText: _phoneErrorText,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter your phone number.';
                }

                return null;
              },
            ),

            const SizedBox(height: AppSpacing.md),

            const _FieldLabel(text: 'Password'),

            const SizedBox(height: AppSpacing.sm),

            TextFormField(
              controller: _passwordController,
              enabled: !_isDisabled,
              obscureText: _hidePassword,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              decoration: authInputDecoration(
                context,
                hintText: 'Enter your password',
                prefixIcon: AppIcons.password,
                errorText: _passwordErrorText,
                suffixIcon: IconButton(
                  onPressed: _isDisabled
                      ? null
                      : () {
                          setState(() {
                            _hidePassword = !_hidePassword;
                          });
                        },
                  tooltip: _hidePassword ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _hidePassword
                        ? AppIcons.visibilityOn
                        : AppIcons.visibilityOff,
                  ),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter a password.';
                }

                if (value.length < 8) {
                  return 'Password must contain at least 8 characters.';
                }

                return null;
              },
            ),

            const SizedBox(height: AppSpacing.md),

            const _FieldLabel(text: 'Confirm Password'),

            const SizedBox(height: AppSpacing.sm),

            TextFormField(
              controller: _confirmPasswordController,
              enabled: !_isDisabled,
              obscureText: _hideConfirmPassword,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              onFieldSubmitted: (_) => _submitForm(),
              decoration: authInputDecoration(
                context,
                hintText: 'Confirm your password',
                prefixIcon: AppIcons.password,
                errorText: _confirmPasswordErrorText,
                suffixIcon: IconButton(
                  onPressed: _isDisabled
                      ? null
                      : () {
                          setState(() {
                            _hideConfirmPassword = !_hideConfirmPassword;
                          });
                        },
                  tooltip: _hideConfirmPassword
                      ? 'Show password'
                      : 'Hide password',
                  icon: Icon(
                    _hideConfirmPassword
                        ? AppIcons.visibilityOn
                        : AppIcons.visibilityOff,
                  ),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please confirm your password.';
                }

                if (value != _passwordController.text) {
                  return 'Passwords do not match.';
                }

                return null;
              },
            ),

            const SizedBox(height: AppSpacing.md),

            SizedBox(
              key: const ValueKey('registration-policy-acknowledgement'),
              width: double.infinity,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    value: _acceptedPolicy,
                    onChanged: _isDisabled
                        ? null
                        : (value) {
                            setState(() {
                              _acceptedPolicy = value ?? false;
                            });
                          },
                  ),

                  const SizedBox(width: AppSpacing.xs),

                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'I am 18 or older and agree to the',
                            style: theme.textTheme.labelSmall,
                          ),
                          PressScale(
                            child: TextButton(
                              onPressed: _isDisabled
                                  ? null
                                  : _showPrivacyPolicy,
                              // The design system's primary text button (gold
                              // primary text from the theme), sized for the
                              // caption line. No colour on the Text itself so the
                              // theme's foreground applies (Franz, Dec 20).
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.xs,
                                ),
                                minimumSize: const Size(0, AppSpacing.xl),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                textStyle: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: AppFontWeight.semiBold,
                                ),
                              ),
                              child: const Text('Privacy & Data Use Policy'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (!_acceptedPolicy && _showValidationErrors) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'You must accept the policy to continue.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],

            const SizedBox(height: AppSpacing.lg),

            SizedBox(
              width: double.infinity,
              child: PressScale(
                child: FilledButton(
                  onPressed: _isDisabled || !_acceptedPolicy
                      ? null
                      : _submitForm,
                  child: BusyLabel(
                    busy: _isLoading,
                    busyLabel: 'Creating account',
                    child: const Text('Create Account'),
                  ),
                ),
              ),
            ),

            if (_showStatusPanel) ...[
              const SizedBox(height: AppSpacing.md),
              _RegistrationStatusPanel(
                key: _statusPanelKey,
                state: widget.state,
                errorMessage: widget.errorMessage,
                codeNotice: widget.codeNotice,
              ),
            ],
          ],
        ),
      ),
      footer: Center(
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Already have an account?', style: theme.textTheme.bodySmall),
            PressScale(
              child: TextButton(
                onPressed: _isLoading ? null : widget.onLogin,
                style: authLinkStyle(context),
                child: const Text('Login'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? get _phoneErrorText {
    if (_showPhoneError) {
      return 'This phone number is already registered.';
    }

    if (_showValidationErrors) {
      return 'Phone number is required.';
    }

    return null;
  }

  String? get _passwordErrorText {
    if (_showWeakPassword) {
      return 'Password is too weak.';
    }

    if (_showValidationErrors) {
      return 'Password is required.';
    }

    return null;
  }

  String? get _confirmPasswordErrorText {
    if (_showPasswordMismatch) {
      return 'Passwords do not match.';
    }

    if (_showValidationErrors) {
      return 'Confirm your password.';
    }

    return null;
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return AuthFieldLabel(text, compact: true);
  }
}

/// Status panel displayed below the Create Account button.
class _RegistrationStatusPanel extends StatelessWidget {
  const _RegistrationStatusPanel({
    super.key,
    required this.state,
    required this.errorMessage,
    required this.codeNotice,
  });

  final RegistrationViewState state;
  final String? errorMessage;
  final AuthFailureNotice? codeNotice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final semanticColors =
        theme.extension<AppSemanticColors>() ??
        (theme.brightness == Brightness.dark
            ? AppSemanticColors.dark
            : AppSemanticColors.light);

    late final String title;
    late final String message;
    late final IconData icon;
    late final Color statusColor;

    switch (state) {
      case RegistrationViewState.phoneAlreadyRegistered:
        title = 'Phone Already Registered';
        message =
            'Use another phone number or sign in to your existing account.';
        icon = AppIcons.error;
        statusColor = semanticColors.error;

      case RegistrationViewState.passwordMismatch:
        title = 'Passwords Do Not Match';
        message = 'Make sure both password fields contain the same password.';
        icon = AppIcons.error;
        statusColor = semanticColors.error;

      case RegistrationViewState.offline:
        title = 'You are Offline';
        message = 'Check your connection and try again.';
        icon = AppIcons.offline;
        statusColor = semanticColors.warning;

      case RegistrationViewState.weakPassword:
        title = 'Weak Password';
        message = 'Create a stronger password and try again.';
        icon = AppIcons.warning;
        statusColor = semanticColors.error;

      case RegistrationViewState.success:
        title = 'Account Created';
        message = 'Your Citizen account was created. Verify your phone next.';
        icon = AppIcons.success;
        statusColor = semanticColors.success;

      case RegistrationViewState.paused:
        title = 'Sign-ups Paused';
        message = signupsPausedMessage;
        icon = AppIcons.warning;
        statusColor = semanticColors.warning;

      case RegistrationViewState.error when codeNotice != null:
        title = codeNotice!.title;
        message = codeNotice!.message;
        icon = AppIcons.warning;
        statusColor = semanticColors.warning;

      case RegistrationViewState.error:
        title = 'Registration Error';
        message = errorMessage ?? 'Something went wrong. Please try again.';
        icon = AppIcons.error;
        statusColor = semanticColors.error;

      default:
        title = '';
        message = '';
        icon = AppIcons.info;
        statusColor = semanticColors.info;
    }

    return AuthStatusAlert(
      title: title,
      message: message,
      icon: icon,
      statusColor: statusColor,
    );
  }
}
