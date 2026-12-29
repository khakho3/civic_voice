import 'package:civic_voice/core/widgets/press_scale.dart';
import '../../../services/auth_failure_message.dart';
import '../../../widgets/validation_attention.dart';
import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/authentication/widgets/auth_presentation.dart';
import 'package:civic_voice/features/authentication/widgets/code_info_button.dart';
import 'package:civic_voice/features/authentication/services/sms_code_listener.dart';
import 'package:civic_voice/widgets/busy_indicator.dart';
import '../../../services/screen_privacy_service.dart';
import '../../../widgets/app_message.dart';

enum OtpPurpose { registration, forgotPassword, changePassword }

class OtpVerificationScreen extends StatefulWidget {
  const OtpVerificationScreen({
    super.key,
    required this.phoneNumber,
    required this.purpose,
    required this.onVerify,
    required this.expiresAt,
    this.onResend,
    this.onBack,
    this.resendCooldownDuration = _defaultResendCooldown,
    this.groupHeadingWithForm = false,
    this.smsCodeListener = listenForSmsCode,
    this.stopSmsCodeListener = stopListeningForSmsCode,
  });

  static const _defaultResendCooldown = Duration(minutes: 2);

  final bool groupHeadingWithForm;

  /// Reads the code from the SMS where the platform allows; tests replace it.
  final SmsCodeListener smsCodeListener;
  final Future<void> Function() stopSmsCodeListener;
  final String phoneNumber;
  final OtpPurpose purpose;
  final DateTime? expiresAt;

  /// Returns true on a correct code, false on a wrong/expired one — the
  /// screen shows an inline error for false rather than the caller
  /// silently proceeding.
  final Future<bool> Function(String code) onVerify;
  final Future<DateTime?> Function()? onResend;
  final VoidCallback? onBack;
  final Duration resendCooldownDuration;

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen>
    with SecureScreenMixin {
  final _codeController = TextEditingController();
  Timer? _timer;
  late DateTime? _expiresAt = widget.expiresAt;
  late Duration? _timeToExpiry = _remainingUntil(_expiresAt);
  late Duration _resendCooldown = widget.resendCooldownDuration;
  bool _verifying = false;
  bool _resending = false;
  bool _resent = false;
  bool _invalidCode = false;
  bool _verificationUnavailable = false;
  String? _verificationMessage;
  String? _resendError;
  AuthFailureNotice? _resendNotice;

  bool get _expired => _timeToExpiry != null && _timeToExpiry!.inSeconds <= 0;
  bool get _canResend =>
      widget.onResend != null && !_resending && _resendCooldown.inSeconds <= 0;
  bool get _canVerify =>
      !_expired &&
      !_verifying &&
      _codeController.text.trim().length == otpLength;

  @override
  void initState() {
    super.initState();
    _codeController.addListener(() => setState(() {}));
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _listenForSms();
  }

  /// Fills the code from the SMS once the platform hands it over, then
  /// verifies it, as if the person typed it and pressed Verify.
  Future<void> _listenForSms() async {
    String? code;
    try {
      code = await widget.smsCodeListener();
    } catch (_) {
      return;
    }
    if (!mounted || code == null || _verifying || _expired) return;
    _codeController.text = code;
    await _verify();
  }

  @override
  void dispose() {
    unawaited(widget.stopSmsCodeListener().catchError((_) {}));
    _timer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  void _tick() {
    if (!mounted) return;
    setState(() {
      _timeToExpiry = _remainingUntil(_expiresAt);
      if (_resendCooldown.inSeconds > 0) {
        _resendCooldown -= const Duration(seconds: 1);
      }
    });
  }

  Future<void> _resend() async {
    if (!_canResend) return;
    setState(() {
      _resending = true;
      _resendError = null;
      _resendNotice = null;
    });
    try {
      final expiresAt = await widget.onResend!.call();
      if (!mounted) return;
      setState(() {
        _expiresAt = expiresAt;
        _timeToExpiry = _remainingUntil(expiresAt);
        _resending = false;
        _resent = true;
        _invalidCode = false;
        _codeController.clear();
        _resendCooldown = widget.resendCooldownDuration;
      });
      _listenForSms();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _resending = false;
        _resendError = authFailureMessage(error);
        _resendNotice = codeRefusal(error);
      });
    }
  }

  Future<void> _verify() async {
    if (!_canVerify) return;
    setState(() {
      _verifying = true;
      _invalidCode = false;
      _verificationUnavailable = false;
    });
    bool verified;
    try {
      verified = await widget.onVerify(_codeController.text.trim());
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _verificationUnavailable = true;
        _verificationMessage = authFailureMessage(error);
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      _verifying = false;
      _invalidCode = !verified;
    });
    if (!verified) ValidationAttention.firstError(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic =
        theme.extension<AppSemanticColors>() ??
        (theme.brightness == Brightness.dark
            ? AppSemanticColors.dark
            : AppSemanticColors.light);

    return AuthScreenLayout(
      groupHeadingWithForm:
          widget.groupHeadingWithForm ||
          widget.purpose == OtpPurpose.forgotPassword,
      onBack: widget.onBack,
      title: _title,
      supportingText: 'We sent a code to ${widget.phoneNumber}.',
      useRecoveryGlass: true,
      form: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AuthFieldLabel('Verification Code'),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _codeController,
            enabled: !_verifying && !_expired,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            maxLength: otpLength,
            autofillHints: const [AutofillHints.oneTimeCode],
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              letterSpacing: AppSpacing.xs,
              fontWeight: AppFontWeight.bold,
            ),
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(otpLength),
            ],
            onSubmitted: (_) => _verify(),
            decoration:
                authInputDecoration(
                  context,
                  hintText: '000000',
                  prefixIcon: AppIcons.sms,
                ).copyWith(
                  counterText: '',
                  errorText: _invalidCode
                      ? 'Check your verification code.'
                      : null,
                ),
          ),
          const SizedBox(height: AppSpacing.xs),
          if (_timeToExpiry case final timeToExpiry?)
            _TimerLine(
              icon: AppIcons.eta,
              text: _expired
                  ? 'Code expired'
                  : 'Code expires in ${_formatDuration(timeToExpiry)}',
              color: _expired ? semantic.error : semantic.info,
            )
          else
            _TimerLine(
              icon: AppIcons.info,
              text: 'Use the latest code sent to your phone.',
              color: semantic.info,
            ),
          const SizedBox(height: AppSpacing.md),
          const _UssdFallbackNotice(),
          const SizedBox(height: AppSpacing.md),
          if (_expired)
            AuthStatusAlert(
              title: 'Code Expired',
              message: 'Request a new code before verifying.',
              icon: AppIcons.warning,
              statusColor: semantic.warning,
            )
          else if (_verificationUnavailable)
            AuthStatusAlert(
              title: 'Unable to Verify',
              message:
                  _verificationMessage ??
                  'Verification is unavailable. Please try again shortly.',
              icon: AppIcons.warning,
              statusColor: semantic.warning,
            )
          else if (_invalidCode)
            AuthStatusAlert(
              title: 'Incorrect Code',
              message: 'That code is wrong or has expired. Try again.',
              icon: AppIcons.error,
              statusColor: semantic.error,
            )
          else if (_resendError != null)
            AuthStatusAlert(
              title: _resendNotice?.title ?? 'Could Not Resend',
              message: _resendError!,
              icon: _resendNotice == null ? AppIcons.error : AppIcons.warning,
              statusColor: _resendNotice == null
                  ? semantic.error
                  : semantic.warning,
            )
          else if (_resent)
            AuthStatusAlert(
              title: 'Code Resent',
              message: 'Check your messages for the latest code.',
              icon: AppIcons.success,
              statusColor: semantic.success,
            ),
          if (_expired ||
              _invalidCode ||
              _verificationUnavailable ||
              _resendError != null ||
              _resent)
            const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: PressScale(
              child: FilledButton(
                onPressed: _canVerify ? _verify : null,
                child: BusyLabel(
                  busy: _verifying,
                  busyLabel: 'Verifying code',
                  child: const Text('Verify Code'),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: PressScale(
                  child: TextButton(
                    onPressed: _canResend ? _resend : null,
                    style: authLinkStyle(context),
                    child: Text(
                      _resending
                          ? 'Resending...'
                          : _canResend
                          ? 'Resend Code'
                          : 'Resend code in ${_formatDuration(_resendCooldown)}',
                    ),
                  ),
                ),
              ),
              const CodeInfoButton(),
            ],
          ),
        ],
      ),
    );
  }

  String get _title {
    return switch (widget.purpose) {
      OtpPurpose.registration => 'Verify Your Phone',
      OtpPurpose.forgotPassword => 'Verify Reset Code',
      OtpPurpose.changePassword => 'Verify Security Code',
    };
  }
}

Duration? _remainingUntil(DateTime? expiresAt) {
  if (expiresAt == null) return null;
  final remaining = expiresAt.difference(DateTime.now());
  return remaining.isNegative ? Duration.zero : remaining;
}

class _UssdFallbackNotice extends StatefulWidget {
  const _UssdFallbackNotice();

  static const message = 'SMS delayed? Dial *920*331#';
  static const code = '*920*331#';

  /// The code as a dial link. '#' must be sent as %23, or the dialler
  /// treats everything from it on as a fragment and drops it.
  static final dialUri = Uri.parse('tel:*920*331%23');

  @override
  State<_UssdFallbackNotice> createState() => _UssdFallbackNoticeState();
}

class _UssdFallbackNoticeState extends State<_UssdFallbackNotice> {
  late final TapGestureRecognizer _dial = TapGestureRecognizer()
    ..onTap = _openDialler;

  Future<void> _openDialler() async {
    // No dialler (desktop, some tablets, or no plugin in tests) throws or
    // returns false: say so instead of failing silently.
    var launched = false;
    try {
      launched = await launchUrl(_UssdFallbackNotice.dialUri);
    } catch (_) {
      launched = false;
    }
    if (!launched && mounted) {
      showAppMessage(
        context,
        'Could not open the dialler. Dial *920*331# from your phone.',
        tone: AppMessageTone.error,
      );
    }
  }

  @override
  void dispose() {
    _dial.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    const message = _UssdFallbackNotice.message;
    const code = _UssdFallbackNotice.code;
    final at = message.indexOf(code);

    // One short line, no box (Franz, Dec 20): the code is the only action.
    return Padding(
      key: const ValueKey('otp-ussd-fallback'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: SizedBox(
        width: double.infinity,
        child: Text.rich(
          textAlign: TextAlign.center,
          TextSpan(
            style: base,
            children: [
              TextSpan(text: message.substring(0, at)),
              TextSpan(
                text: code,
                recognizer: _dial,
                mouseCursor: SystemMouseCursors.click,
                style: TextStyle(
                  // Same colour as the app's other inline text links.
                  color:
                      theme.textButtonTheme.style?.foregroundColor?.resolve(
                        const {},
                      ) ??
                      theme.colorScheme.primary,
                  fontWeight: AppFontWeight.semiBold,
                  decoration: TextDecoration.underline,
                ),
              ),
              TextSpan(text: message.substring(at + code.length)),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimerLine extends StatelessWidget {
  const _TimerLine({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: AppIconSize.sm, color: color),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

String _formatDuration(Duration duration) {
  final safeDuration = duration.isNegative ? Duration.zero : duration;
  final minutes = safeDuration.inMinutes;
  final seconds = safeDuration.inSeconds % 60;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}
