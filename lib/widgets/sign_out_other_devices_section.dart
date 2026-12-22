import 'package:flutter/material.dart';

import 'confirm_dialog.dart';
import 'profile_action_row.dart';
import 'profile_section.dart';

/// Account management > Security. One plain confirmation, no typing (Franz,
/// Dec 22). This device stays signed in; every other device is signed out.
class SignOutOtherDevicesSection extends StatefulWidget {
  const SignOutOtherDevicesSection({super.key, required this.onSignOut});

  /// Returns true when this device stayed signed in.
  final Future<bool> Function() onSignOut;

  @override
  State<SignOutOtherDevicesSection> createState() =>
      _SignOutOtherDevicesSectionState();
}

class _SignOutOtherDevicesSectionState
    extends State<SignOutOtherDevicesSection> {
  bool _busy = false;
  String? _result;

  Future<void> _start() async {
    if (_busy) return;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Sign out other devices?',
      message:
          'You stay signed in here. Any other phone or browser will need to '
          'sign in again.',
      confirmLabel: 'Sign out',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    String result;
    try {
      final stayed = await widget.onSignOut();
      result = stayed
          ? 'Done. Only this device is signed in now.'
          : 'Done. Sign in again on this device to carry on.';
    } catch (_) {
      result = 'Other devices could not be signed out. Try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = result;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ProfileSection(
      title: 'Security',
      children: [
        ProfileActionRow(
          icon: Icons.devices_outlined,
          label: 'Sign out other devices',
          caption: _busy
              ? 'Signing out other devices'
              : _result ?? 'Signs you out everywhere except this device.',
          onTap: _busy ? null : _start,
        ),
      ],
    );
  }
}
