import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/press_scale.dart';
import 'app_message.dart';

/// Message and call, beside a name that is already there. Nothing without a
/// number to reach.
class ContactActions extends StatelessWidget {
  const ContactActions({super.key, required this.name, required this.phone});

  final String name;
  final String? phone;

  static bool reachable(String? phone) =>
      phone != null && RegExp(r'\d').hasMatch(phone);

  Future<void> _launch(BuildContext context, String scheme) async {
    // A device with no tel: or sms: app throws instead of returning false.
    var launched = false;
    try {
      launched = await launchUrl(
        Uri(scheme: scheme, path: phone!.replaceAll(' ', '')),
      );
    } catch (_) {
      launched = false;
    }
    if (!launched && context.mounted) {
      showAppMessage(
        context,
        'Could not open $scheme on this device.',
        tone: AppMessageTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!reachable(phone)) return const SizedBox.shrink();
    final color = AppSemanticColors.of(context).actionText;
    Widget action(String tooltip, IconData icon, String scheme) => PressScale(
      child: IconButton(
        tooltip: tooltip,
        icon: Icon(icon, size: AppIconSize.md, color: color),
        onPressed: () => _launch(context, scheme),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        action('Message $name', AppIcons.sms, 'sms'),
        action('Call $name', AppIcons.phone, 'tel'),
      ],
    );
  }
}
