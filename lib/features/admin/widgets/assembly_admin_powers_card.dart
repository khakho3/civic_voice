import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/api_client.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/settings_section.dart';
import '../../../widgets/profile_info_button.dart';

/// One Role Management switch: what every Assembly Admin may do.
class AssemblyAdminPower {
  const AssemblyAdminPower({
    required this.id,
    required this.label,
    required this.on,
    this.title,
  });

  final String id;

  /// Short name ("Manage teams"); [label] is the one-line description.
  final String? title;
  final String label;
  final bool on;

  /// Reads `assemblyAdminPowers` from GET /api/admin/roles, or null when the
  /// shape isn't what the API promises.
  static List<AssemblyAdminPower>? listFrom(Map<String, dynamic>? data) {
    final raw = data?['assemblyAdminPowers'];
    if (raw is! List || raw.length > 20) return null;
    final out = <AssemblyAdminPower>[];
    for (final item in raw) {
      if (item is! Map ||
          item['id'] is! String ||
          item['label'] is! String ||
          item['on'] is! bool ||
          (item['title'] != null && item['title'] is! String)) {
        return null;
      }
      out.add(
        AssemblyAdminPower(
          id: item['id'] as String,
          title: item['title'] as String?,
          label: item['label'] as String,
          on: item['on'] as bool,
        ),
      );
    }
    return out;
  }
}

typedef PowersLoader = Future<Map<String, dynamic>> Function();
typedef PowersSaver =
    Future<Map<String, dynamic>> Function(Map<String, bool> changes);

/// Super Admin switches for Assembly Admin powers (Role Management).
/// Turning a power on needs ALLOW typed, because it widens access for every
/// Assembly Admin; turning one off is a plain confirm. Shows nothing when
/// the API can't be read, so the rest of the screen stays as it was.
class AssemblyAdminPowersCard extends StatefulWidget {
  const AssemblyAdminPowersCard({super.key, this.load, this.save});

  final PowersLoader? load;
  final PowersSaver? save;

  @override
  State<AssemblyAdminPowersCard> createState() =>
      _AssemblyAdminPowersCardState();
}

class _AssemblyAdminPowersCardState extends State<AssemblyAdminPowersCard> {
  List<AssemblyAdminPower>? _powers;
  String? _busyId;
  String? _error;

  static Future<String> _token() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('signed out');
    return token;
  }

  Future<Map<String, dynamic>> _load() => widget.load != null
      ? widget.load!()
      : _token().then((t) => ApiClient.instance.getAdminRoles(idToken: t));

  Future<Map<String, dynamic>> _save(Map<String, bool> changes) =>
      widget.save != null
      ? widget.save!(changes)
      : _token().then(
          (t) => ApiClient.instance.updateAssemblyAdminPowers(
            idToken: t,
            powers: changes,
          ),
        );

  @override
  void initState() {
    super.initState();
    _load()
        .then((data) {
          if (mounted)
            setState(() => _powers = AssemblyAdminPower.listFrom(data));
        })
        .catchError((_) {});
  }

  Future<void> _toggle(AssemblyAdminPower power, bool on) async {
    final confirmed = await showConfirmDialog(
      context,
      title: on
          ? 'Give every Assembly Admin this power?'
          : 'Take this power from every Assembly Admin?',
      message: on
          ? '${power.title == null ? '' : '${power.title}: '}${power.label}. Every Assembly Admin can do this in their own assembly as soon as you confirm.'
          : '${power.title == null ? '' : '${power.title}: '}${power.label}. Assembly Admins lose this straight away. Super Admins keep it.',
      confirmLabel: on ? 'Allow' : 'Turn off',
      destructive: on,
      confirmWord: on ? 'ALLOW' : null,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _busyId = power.id;
      _error = null;
    });
    try {
      final result = await _save({power.id: on});
      if (!mounted) return;
      setState(() {
        _powers =
            AssemblyAdminPower.listFrom(result) ??
            [
              for (final item in _powers!)
                item.id == power.id
                    ? AssemblyAdminPower(
                        id: item.id,
                        title: item.title,
                        label: item.label,
                        on: on,
                      )
                    : item,
            ];
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'The change could not be saved. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final powers = _powers;
    if (powers == null || powers.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return SettingsSection(
      key: const ValueKey('assembly-admin-powers'),
      icon: AppIcons.roleManagement,
      title: 'Assembly Admin powers',
      info: const ProfileInfoButton(
        title: 'Assembly Admin powers',
        message:
            'These apply to every Assembly Admin, only inside their own assembly. Super Admins keep every power, and each change is recorded in Activity.',
      ),
      children: [
        for (final power in powers)
          SettingsRow(
            label: power.title ?? power.label,
            description: power.title == null ? null : power.label,
            centerTrailing: true,
            trailing: Switch.adaptive(
              value: power.on,
              onChanged: _busyId != null
                  ? null
                  : (value) => _toggle(power, value),
            ),
          ),
        if (_error != null)
          Text(
            _error!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
      ],
    );
  }
}
