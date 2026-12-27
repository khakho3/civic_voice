import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/press_scale.dart';
import '../../../widgets/app_message.dart';
import 'auth_presentation.dart';

/// The website's contact form, on "Something else". Help itself needs a
/// signed-in account, so someone locked out writes from here.
const helpFormUrl = String.fromEnvironment(
  'HELP_FORM_URL',
  defaultValue: 'https://civicvoice.eraaxis.com/?contact=other#contact',
);

/// "Need help?" under sign-in and password reset, opened like the Privacy
/// Notice in an in-app browser tab.
class NeedHelpLink extends StatelessWidget {
  const NeedHelpLink({super.key, this.launch});

  /// Test seam.
  final Future<bool> Function(Uri uri)? launch;

  Future<void> _open(BuildContext context) async {
    final uri = Uri.parse(helpFormUrl);
    var opened = false;
    try {
      opened =
          await (launch?.call(uri) ??
              launchUrl(uri, mode: LaunchMode.inAppBrowserView));
    } catch (_) {}
    if (!opened && context.mounted) {
      showAppMessage(
        context,
        'Could not open this link.',
        tone: AppMessageTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) => PressScale(
    child: TextButton(
      onPressed: () => _open(context),
      style: authLinkStyle(context),
      child: const Text('Need help?'),
    ),
  );
}
