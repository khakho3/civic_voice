import 'package:flutter/material.dart';

import '../../../widgets/busy_indicator.dart';

import 'package:firebase_core/firebase_core.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/app_version.dart';
import '../../../widgets/app_dropdown_field.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/coming_soon_badge.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/profile_info_button.dart';
import '../models/admin_system_settings_data.dart';
import '../services/admin_system_settings_directory.dart';
import '../widgets/admin_scaffold.dart';

/// Content width at which Security & Access moves beside the other sections.
const double adminSettingsSplitWidth = 880;

/// ADM-007 — System Settings.
///
/// Approved states (Figma "06/Settings" export): Default, Loading,
/// Offline, Error ("Something went wrong"), Unauthorized — the screen's
/// own load state, [AdminSystemSettingsViewState] — plus Saving, Saved,
/// Failed, which are outcomes of the in-place "Save Changes" action and
/// kept out of that enum entirely; see [SystemSettingsSaveState]'s own
/// doc comment for why, and why [failed] specifically is preview-only via
/// [initialSaveState].
///
/// Export quirks, resolved by content rather than folder/file name (the
/// same kind of split-across-two-folders slip seen throughout this app):
/// - "error" (light only) pairs with "errort" (a typo, dark only) as
///   Error's two theme variants; "unauthorized" (light only) pairs with
///   "dunauthorized" (dark only) the same way.
/// - The "empty" folder's dark frame is actually a duplicate of the
///   Saving frame, not a real Empty state — there's no genuine Empty
///   state for this screen anyway (it's a fixed settings form, not a
///   list, matching Dashboard's own lack of one), so this pairs with
///   Saving's light-only frame as its missing dark variant instead of
///   introducing an unneeded state.
///
/// The approved export's "Platform Name" field was dropped entirely — see
/// [SystemSettingsData]'s doc comment for why. A later pass dropped
/// "Default Language" down to a frozen, badge-only row (no multi-language
/// content anywhere in the app), removed "Enforce two-factor
/// authentication" entirely (out of scope for this system), removed the
/// whole "Data Retention" section (no real storage/backup process to
/// govern), and — the one real bug fix in that pass — made "Maintenance
/// Mode" and "Public status page" genuinely inert (`Switch.onChanged:
/// null`) rather than a live switch sitting next to a "Coming Soon" badge
/// that implied it wasn't.
///
/// Backed by [AdminSystemSettingsDirectory] rather than screen-local
/// state — "Save Changes" used to silently reset back to
/// [mockSystemSettings] every time this screen was left and reopened,
/// which also meant nothing else in the app could ever observe a real
/// saved value. [AdminSystemActivityScreen]'s audit-logging gate and
/// [IdleSessionTimer]'s session-timeout duration both read the same
/// directory this screen writes to.
///
/// "Reset Changes"/"Save Changes" only appear once the draft differs from
/// the last-saved snapshot — matching the export's own Default frame
/// (no button row) versus its Saving/Failed frames (button row visible).
enum AdminSystemSettingsViewState {
  loading,
  loaded,
  offline,
  error,
  unauthorized,
}

class AdminSystemSettingsScreen extends StatefulWidget {
  const AdminSystemSettingsScreen({
    super.key,
    this.initialState = AdminSystemSettingsViewState.loaded,
    this.initialSaveState = SystemSettingsSaveState.idle,
    this.onNavigateToDashboard,
    this.onNavigateToUsers,
    this.onNavigateToRoles,
    this.onNavigateToActivity,
    this.onNavigateToMaintenanceTeams,
    this.onOpenProfile,
    this.onNotificationsTap,
  });

  final AdminSystemSettingsViewState initialState;

  /// Preview/test hook for [SystemSettingsSaveState.failed] — see that
  /// enum's own doc comment for why it has no other way to be reached.
  final SystemSettingsSaveState initialSaveState;

  /// Wired by the app shell so the bottom nav can switch tabs.
  final VoidCallback? onNavigateToDashboard;
  final VoidCallback? onNavigateToUsers;

  /// Opens ADM-004 Role Management via [AdminScaffold]'s drawer.
  final VoidCallback? onNavigateToRoles;

  final VoidCallback? onNavigateToActivity;
  final VoidCallback? onNavigateToMaintenanceTeams;

  /// Forwarded to [AdminScaffold]'s drawer.
  final VoidCallback? onOpenProfile;

  final VoidCallback? onNotificationsTap;

  @override
  State<AdminSystemSettingsScreen> createState() =>
      _AdminSystemSettingsScreenState();
}

class _AdminSystemSettingsScreenState extends State<AdminSystemSettingsScreen> {
  late AdminSystemSettingsViewState _state = widget.initialState;
  late SystemSettingsSaveState _saveState = widget.initialSaveState;
  SystemSettingsData _original =
      AdminSystemSettingsDirectory.instance.settings.value;
  late SystemSettingsData _draft = _original;

  @override
  void initState() {
    super.initState();
    AdminSystemSettingsDirectory.instance.settings.addListener(
      _syncSavedSettings,
    );
    AdminSystemSettingsDirectory.instance.state.addListener(
      _syncDirectoryState,
    );
    if (Firebase.apps.isNotEmpty &&
        widget.initialState == AdminSystemSettingsViewState.loaded &&
        !AdminSystemSettingsDirectory.instance.hasLiveSnapshot) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  @override
  void dispose() {
    AdminSystemSettingsDirectory.instance.settings.removeListener(
      _syncSavedSettings,
    );
    AdminSystemSettingsDirectory.instance.state.removeListener(
      _syncDirectoryState,
    );
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AdminSystemSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialState != oldWidget.initialState) {
      _state = widget.initialState;
    }
  }

  void _syncSavedSettings() {
    if (!mounted || _draft != _original) return;
    setState(() {
      _original = AdminSystemSettingsDirectory.instance.settings.value;
      _draft = _original;
    });
  }

  void _syncDirectoryState() {
    if (mounted) setState(() {});
  }

  bool get _hasLiveSnapshot =>
      AdminSystemSettingsDirectory.instance.hasLiveSnapshot;

  bool get _canRetry => AdminSystemSettingsDirectory.instance.canRefresh;

  bool get _showStaleSettings =>
      AdminSystemSettingsDirectory.instance.state.value ==
          AdminSystemSettingsDirectoryState.failed &&
      _hasLiveSnapshot;

  Future<void> _load() async {
    if (!_canRetry) return;
    setState(() => _state = AdminSystemSettingsViewState.loading);
    try {
      await AdminSystemSettingsDirectory.instance.refresh();
      if (mounted) {
        setState(() => _state = AdminSystemSettingsViewState.loaded);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _state = _hasLiveSnapshot
              ? AdminSystemSettingsViewState.loaded
              : AdminSystemSettingsViewState.error,
        );
      }
    }
  }

  void _update(SystemSettingsData Function(SystemSettingsData) update) {
    if (_saveState == SystemSettingsSaveState.saving) return;
    setState(() {
      _draft = update(_draft);
      _saveState = SystemSettingsSaveState.idle;
    });
  }

  void _resetChanges() {
    if (_saveState == SystemSettingsSaveState.saving) return;
    setState(() {
      _draft = _original;
      _saveState = SystemSettingsSaveState.idle;
    });
  }

  Future<void> _saveChanges() async {
    if (_saveState == SystemSettingsSaveState.saving) return;
    final turningOn = _draft.maintenanceMode && !_original.maintenanceMode;
    final windowChanged =
        _draft.maintenanceWindowSupported &&
        !_draft.sameMaintenanceWindow(_original);
    if (windowChanged && _draft.maintenanceWindowError() != null) return;
    final scheduling = windowChanged && _draft.hasMaintenanceWindow;
    final cancelling = windowChanged && !_draft.hasMaintenanceWindow;
    if (minAppVersionError(_draft.minAppVersion) != null) return;
    if (supportEmailError(_draft.supportEmail) != null ||
        supportPhoneError(_draft.supportPhone) != null) {
      return;
    }
    final versionChanged =
        _draft.minAppVersion.trim() != _original.minAppVersion.trim();
    final requiringUpdate =
        versionChanged && _draft.minAppVersion.trim().isNotEmpty;
    final removingMinimum =
        versionChanged && _draft.minAppVersion.trim().isEmpty;
    final announcing =
        _draft.announcementSupported &&
        _draft.announcementChangedFrom(_original);
    final announcementText = _draft.announcementMessage.trim();
    final notifying =
        announcing &&
        announcementText.isNotEmpty &&
        _draft.sendAnnouncementPush;
    final pausing = _draft.reportsPaused && !_original.reportsPaused;
    final resuming = !_draft.reportsPaused && _original.reportsPaused;
    final pausingSignups = _draft.signupsPaused && !_original.signupsPaused;
    final resumingSignups = !_draft.signupsPaused && _original.signupsPaused;
    final (title, message, confirmLabel) = turningOn
        ? (
            'Turn on maintenance mode?',
            'Everyone except Super Admins will see the maintenance page and lose access until a Super Admin turns it off.',
            'Turn on',
          )
        : pausing
        ? (
            'Pause new reports?',
            'Nobody can send a new report until a Super Admin resumes them. People can still sign in, track reports and confirm an existing issue.',
            'Pause reports',
          )
        : resuming
        ? (
            'Take new reports again?',
            'Citizens can send new reports again straight away.',
            'Resume reports',
          )
        : pausingSignups
        ? (
            'Pause new sign-ups?',
            'Nobody can create a citizen account or start a guest session until a Super Admin turns this off. Everyone who already has an account keeps using CivicVoice.',
            'Pause sign-ups',
          )
        : resumingSignups
        ? (
            'Take new sign-ups again?',
            'People can create citizen accounts and start guest sessions again as soon as you save.',
            'Resume sign-ups',
          )
        : announcing && announcementText.isEmpty
        ? (
            'Remove the announcement?',
            'The banner is taken down for everyone.',
            'Remove',
          )
        : notifying
        ? (
            'Post and notify everyone?',
            'Everyone sees the banner, and every account gets a phone notification and an inbox entry. A sent notification cannot be taken back.',
            'Post and notify',
          )
        : announcing
        ? (
            _original.announcementMessage.trim().isEmpty
                ? 'Post this announcement?'
                : 'Change the announcement?',
            'Everyone sees it as a banner they can close. No phone notification is sent.',
            _original.announcementMessage.trim().isEmpty ? 'Post' : 'Change',
          )
        : requiringUpdate
        ? (
            'Require an app update?',
            'Phones running a version older than ${_draft.minAppVersion.trim()} are asked to update before they can use CivicVoice. The web is not affected.',
            'Require update',
          )
        : removingMinimum
        ? (
            'Remove the minimum app version?',
            'Every phone app version can use CivicVoice again.',
            'Remove minimum',
          )
        : scheduling
        ? (
            'Schedule maintenance?',
            'Everyone except Super Admins loses access from ${formatMaintenanceTime(context, _draft.maintenanceWindowStart!)} to ${formatMaintenanceTime(context, _draft.maintenanceWindowEnd!)}. They see a notice from 24 hours before.',
            'Schedule',
          )
        : cancelling
        ? (
            'Cancel planned maintenance?',
            'The planned window and its notice are removed. Access stays as it is now.',
            'Cancel window',
          )
        : (
            'Save system settings?',
            'These changes apply across CivicVoice. Existing audit history stays visible when collection is off.',
            'Save Changes',
          );
    final confirmed = await showConfirmDialog(
      context,
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      destructive: true,
      confirmWord: turningOn ? 'MAINTENANCE' : null,
    );
    if (!confirmed ||
        !mounted ||
        _saveState == SystemSettingsSaveState.saving) {
      return;
    }

    setState(() => _saveState = SystemSettingsSaveState.saving);
    try {
      await AdminSystemSettingsDirectory.instance.save(_draft);
      if (!mounted) return;
      setState(() {
        _original = AdminSystemSettingsDirectory.instance.settings.value;
        _draft = _original;
        _saveState = SystemSettingsSaveState.saved;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _saveState = SystemSettingsSaveState.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final directoryState = AdminSystemSettingsDirectory.instance.state.value;
    final directoryLoading =
        directoryState == AdminSystemSettingsDirectoryState.loading;
    final directoryUnavailable =
        directoryState == AdminSystemSettingsDirectoryState.unavailable;
    final showUnavailable =
        directoryUnavailable &&
        !_hasLiveSnapshot &&
        (_state == AdminSystemSettingsViewState.loaded ||
            (_state == AdminSystemSettingsViewState.loading && !_canRetry));
    return AdminScaffold(
      selectedTab: AdminTab.settings,
      onNotificationsTap: widget.onNotificationsTap,
      onTabSelected: (tab) {
        if (tab == AdminTab.dashboard) widget.onNavigateToDashboard?.call();
        if (tab == AdminTab.users) widget.onNavigateToUsers?.call();
        if (tab == AdminTab.activity) widget.onNavigateToActivity?.call();
        if (tab == AdminTab.maintenance) {
          widget.onNavigateToMaintenanceTeams?.call();
        }
      },
      onOpenRoleManagement: widget.onNavigateToRoles,
      onOpenMaintenanceTeams: widget.onNavigateToMaintenanceTeams,
      onOpenProfile: widget.onOpenProfile,
      body: directoryLoading
          ? const _LoadingSkeleton()
          : showUnavailable
          ? _UnavailableSystemSettings(onRetry: _canRetry ? _load : null)
          : switch (_state) {
              AdminSystemSettingsViewState.loading => const _LoadingSkeleton(),
              AdminSystemSettingsViewState.loaded => _SettingsForm(
                original: _original,
                draft: _draft,
                saveState: _saveState,
                showStaleSettings: _showStaleSettings,
                onUpdate: _update,
                onReset: _resetChanges,
                onSave: _saveChanges,
              ),
              _ => Center(
                child: Padding(
                  padding: EdgeInsets.only(
                    top: AdminScaffold.contentPadding(context).top,
                    bottom: AdminScaffold.contentPadding(context).bottom,
                    left: AppSpacing.md,
                    right: AppSpacing.md,
                  ),
                  child: switch (_state) {
                    AdminSystemSettingsViewState.offline => AppStateMessage(
                      icon: AppIcons.offline,
                      badgeColor: AppColors.error,
                      title: 'You\'re offline',
                      message:
                          'Check your connection and retry loading system '
                          'settings.',
                      primaryActionLabel: 'Retry connection',
                      onPrimaryAction: _canRetry ? _load : null,
                      primaryActionColor: AppColors.error,
                      bordered: true,
                    ),
                    AdminSystemSettingsViewState.error => AppStateMessage(
                      icon: AppIcons.warning,
                      badgeColor: AppColors.error,
                      title: 'Something went wrong',
                      message: 'Unable to load system settings right now.',
                      primaryActionLabel: 'Retry',
                      onPrimaryAction: _canRetry ? _load : null,
                      primaryActionColor: AppColors.error,
                      bordered: true,
                    ),
                    _ => const AppStateMessage(
                      icon: AppIcons.permissionDenied,
                      badgeColor: AppColors.error,
                      title: 'Unauthorized Access',
                      message:
                          'Administrative privileges are required to manage '
                          'system settings.',
                      bordered: true,
                    ),
                  },
                ),
              ),
            },
    );
  }
}

// ---------------------------------------------------------------------------
// Form
// ---------------------------------------------------------------------------

String formatMaintenanceTime(BuildContext context, DateTime time) {
  final l = MaterialLocalizations.of(context);
  return '${l.formatMediumDate(time)}, ${l.formatTimeOfDay(TimeOfDay.fromDateTime(time))}';
}

/// Start and end of a planned maintenance window. Each opens the date
/// picker, then the time picker. The longer explanation sits behind the
/// info button.
class _MaintenanceWindowRow extends StatelessWidget {
  const _MaintenanceWindowRow({
    required this.draft,
    required this.showError,
    required this.enabled,
    required this.onUpdate,
  });

  final SystemSettingsData draft;
  final bool showError;
  final bool enabled;
  final void Function(SystemSettingsData Function(SystemSettingsData)) onUpdate;

  Future<DateTime?> _pick(BuildContext context, DateTime? current) async {
    final now = DateTime.now();
    final initial = current ?? now.add(const Duration(days: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(
        const Duration(
          days: SystemSettingsData.maintenanceWindowLeadMaxDays + 7,
        ),
      ),
    );
    if (date == null || !context.mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = showError ? draft.maintenanceWindowError() : null;
    Widget field(String label, Key key, DateTime? value, bool isStart) {
      return OutlinedButton.icon(
        key: key,
        onPressed: !enabled
            ? null
            : () async {
                final picked = await _pick(context, value);
                if (picked == null) return;
                onUpdate(
                  (d) => isStart
                      ? d.copyWith(maintenanceWindowStart: picked)
                      : d.copyWith(maintenanceWindowEnd: picked),
                );
              },
        icon: const Icon(AppIcons.calendar, size: 18),
        label: Text(
          value == null
              ? '$label: not set'
              : '$label: ${formatMaintenanceTime(context, value)}',
          overflow: TextOverflow.ellipsis,
        ),
        style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
      );
    }

    return Padding(
      key: const ValueKey('maintenance-window-row'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Planned window', style: theme.textTheme.bodyLarge),
              const ProfileInfoButton(
                title: 'Planned window',
                message:
                    'Schedule maintenance ahead of time instead of switching it on by hand.',
                items: [
                  'Everyone sees a notice from 24 hours before it starts.',
                  'Only Super Admins can use CivicVoice while it runs.',
                  'Access comes back on its own when it ends.',
                  'It must start within ${SystemSettingsData.maintenanceWindowLeadMaxDays} days and last at most ${SystemSettingsData.maintenanceWindowLengthMaxDays} days.',
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          LayoutBuilder(
            builder: (context, constraints) {
              final start = field(
                'Starts',
                const ValueKey('maintenance-window-start'),
                draft.maintenanceWindowStart,
                true,
              );
              final end = field(
                'Ends',
                const ValueKey('maintenance-window-end'),
                draft.maintenanceWindowEnd,
                false,
              );
              if (constraints.maxWidth >= 480) {
                return Row(
                  children: [
                    Expanded(child: start),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(child: end),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  start,
                  const SizedBox(height: AppSpacing.xs),
                  end,
                ],
              );
            },
          ),
          if (error != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              error,
              key: const ValueKey('maintenance-window-error'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
          if (draft.hasMaintenanceWindow)
            TextButton(
              key: const ValueKey('maintenance-window-clear'),
              onPressed: enabled
                  ? () => onUpdate(
                      (d) => d.copyWith(clearMaintenanceWindow: true),
                    )
                  : null,
              child: const Text('Clear window'),
            ),
        ],
      ),
    );
  }
}

class _MaintenanceMessageField extends StatefulWidget {
  const _MaintenanceMessageField({
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.fieldKey = const ValueKey('maintenance-message-field'),
    this.label = 'Maintenance message',
    this.hint =
        'Shown to everyone on the maintenance page and the advance notice',
    this.maxLength = SystemSettingsData.maintenanceMessageMax,
  });

  final String value;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final Key fieldKey;
  final String label;
  final String hint;
  final int maxLength;

  @override
  State<_MaintenanceMessageField> createState() =>
      _MaintenanceMessageFieldState();
}

class _MaintenanceMessageFieldState extends State<_MaintenanceMessageField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );

  @override
  void didUpdateWidget(covariant _MaintenanceMessageField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reset and save both replace the draft from outside the field.
    if (widget.value != _controller.text) _controller.text = widget.value;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: TextField(
        key: widget.fieldKey,
        controller: _controller,
        enabled: widget.enabled,
        minLines: 2,
        maxLines: 4,
        maxLength: widget.maxLength,
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
        ),
        onChanged: widget.onChanged,
      ),
    );
  }
}

/// Null when [value] is empty or a plain release version like 1.4.0.
String? minAppVersionError(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return null;
  return parseMinimumVersion(trimmed) == null
      ? 'Use a version like 1.4.0.'
      : null;
}

/// Null when [value] is empty or a plain email address, as the API checks.
String? supportEmailError(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return null;
  final ok =
      trimmed.length <= SystemSettingsData.supportEmailMax &&
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(trimmed);
  return ok ? null : 'Use an email address like help@example.com.';
}

/// Null when [value] is empty or 7 to 15 digits with spaces, brackets,
/// dashes and a leading +, as the API checks.
String? supportPhoneError(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return null;
  final digits = trimmed.replaceAll(RegExp(r'\D'), '').length;
  final ok =
      trimmed.length <= SystemSettingsData.supportPhoneMax &&
      RegExp(r'^\+?[\d\s()-]+$').hasMatch(trimmed) &&
      digits >= 7 &&
      digits <= 15;
  return ok ? null : 'Use a phone number like +233 30 000 0000.';
}

class _SupportContactField extends StatefulWidget {
  const _SupportContactField({
    required this.fieldKey,
    required this.label,
    required this.hint,
    required this.keyboardType,
    required this.maxLength,
    required this.error,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final Key fieldKey;
  final String label;
  final String hint;
  final TextInputType keyboardType;
  final int maxLength;
  final String? Function(String) error;
  final String value;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<_SupportContactField> createState() => _SupportContactFieldState();
}

class _SupportContactFieldState extends State<_SupportContactField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );

  @override
  void didUpdateWidget(covariant _SupportContactField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reset and save both replace the draft from outside the field.
    if (widget.value != _controller.text) _controller.text = widget.value;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: TextField(
        key: widget.fieldKey,
        controller: _controller,
        enabled: widget.enabled,
        keyboardType: widget.keyboardType,
        autocorrect: false,
        maxLength: widget.maxLength,
        decoration: InputDecoration(
          labelText: widget.label,
          hintText: widget.hint,
          helperText: 'Leave empty for none',
          helperMaxLines: 2,
          errorText: widget.error(_controller.text),
          counterText: '',
        ),
        onChanged: (v) {
          setState(() {});
          widget.onChanged(v);
        },
      ),
    );
  }
}

class _MinAppVersionField extends StatefulWidget {
  const _MinAppVersionField({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String value;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  State<_MinAppVersionField> createState() => _MinAppVersionFieldState();
}

class _MinAppVersionFieldState extends State<_MinAppVersionField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );

  @override
  void didUpdateWidget(covariant _MinAppVersionField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reset and save both replace the draft from outside the field.
    if (widget.value != _controller.text) _controller.text = widget.value;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: TextField(
        key: const ValueKey('min-app-version-field'),
        controller: _controller,
        enabled: widget.enabled,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: 'Oldest app version allowed',
          hintText: '1.4.0',
          helperText: 'Leave empty for no minimum',
          helperMaxLines: 2,
          errorText: minAppVersionError(_controller.text),
        ),
        onChanged: (v) {
          setState(() {});
          widget.onChanged(v);
        },
      ),
    );
  }
}

class _SettingsForm extends StatelessWidget {
  const _SettingsForm({
    required this.original,
    required this.draft,
    required this.saveState,
    required this.showStaleSettings,
    required this.onUpdate,
    required this.onReset,
    required this.onSave,
  });

  final SystemSettingsData original;
  final SystemSettingsData draft;
  final SystemSettingsSaveState saveState;
  final bool showStaleSettings;
  final void Function(SystemSettingsData Function(SystemSettingsData)) onUpdate;
  final VoidCallback onReset;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final chromeInset = AdminScaffold.contentPadding(context);
    final dirty = draft != original;
    final isSaving = saveState == SystemSettingsSaveState.saving;
    final invalidWindow =
        !draft.sameMaintenanceWindow(original) &&
        draft.maintenanceWindowError() != null;
    final invalidVersion =
        minAppVersionError(draft.minAppVersion) != null ||
        supportEmailError(draft.supportEmail) != null ||
        supportPhoneError(draft.supportPhone) != null;

    final general = _SystemPreferencesSection(
      title: 'Availability',
      icon: AppIcons.cloud,
      children: [
        if (draft.maintenanceSupported) ...[
          _SystemPreferenceRow(
            label: 'Maintenance Mode',
            description:
                'Only Super Admins can use CivicVoice while this is on.',
            trailing: Switch(
              key: const ValueKey('maintenance-mode-switch'),
              value: draft.maintenanceMode,
              onChanged: isSaving
                  ? null
                  : (v) => onUpdate((d) => d.copyWith(maintenanceMode: v)),
            ),
          ),
          _SettingsDisclosure(
            id: 'maintenance',
            label: draft.maintenanceWindowSupported
                ? 'Planned window and message'
                : 'Maintenance message',
            summary: [
              if (draft.maintenanceWindowSupported)
                draft.hasMaintenanceWindow
                    ? 'Window planned'
                    : 'No planned window',
              draft.maintenanceMessage.trim().isEmpty
                  ? 'Default message'
                  : 'Custom message',
            ].join(' · '),
            forceOpen: invalidWindow,
            children: [
              if (draft.maintenanceWindowSupported)
                _MaintenanceWindowRow(
                  draft: draft,
                  showError: !draft.sameMaintenanceWindow(original),
                  enabled: !isSaving,
                  onUpdate: onUpdate,
                ),
              _MaintenanceMessageField(
                value: draft.maintenanceMessage,
                enabled: !isSaving,
                onChanged: (v) =>
                    onUpdate((d) => d.copyWith(maintenanceMessage: v)),
              ),
            ],
          ),
        ] else
          _SystemPreferenceRow(
            label: 'Maintenance Mode',
            badge: const ComingSoonBadge(),
            description:
                'Restricts platform access during approved maintenance.',
            trailing: const Switch(value: false, onChanged: null),
          ),
        if (draft.announcementSupported)
          _SettingsDisclosure(
            id: 'announcement',
            label: 'Announcement',
            summary: _preview(draft.announcementMessage, 'No announcement'),
            info: const ProfileInfoButton(
              title: 'Announcement',
              message:
                  'A short message for everyone using CivicVoice, like planned water works or a new feature. It shows as a banner on the web and in the phone app, and each person can close it. A new or changed announcement shows again. Phone notifications go to every account and cannot be taken back. Clear the text to remove it.',
            ),
            children: [
              _MaintenanceMessageField(
                fieldKey: const ValueKey('announcement-message-field'),
                label: 'Announcement for everyone',
                hint: 'Leave empty for no announcement',
                maxLength: SystemSettingsData.announcementMessageMax,
                value: draft.announcementMessage,
                enabled: !isSaving,
                onChanged: (v) =>
                    onUpdate((d) => d.copyWith(announcementMessage: v)),
              ),
              if (draft.announcementChangedFrom(original) &&
                  draft.announcementMessage.trim().isNotEmpty)
                _SystemPreferenceRow(
                  label: 'Also send as a phone notification',
                  description: 'Goes to every account and its inbox.',
                  trailing: Switch(
                    key: const ValueKey('announcement-push-switch'),
                    value: draft.sendAnnouncementPush,
                    onChanged: isSaving
                        ? null
                        : (v) => onUpdate(
                            (d) => d.copyWith(sendAnnouncementPush: v),
                          ),
                  ),
                ),
            ],
          ),
        if (draft.reportsPausedSupported) ...[
          _SystemPreferenceRow(
            label: 'Pause new reports',
            description:
                'Stops new reports for a while. Tracking and confirming an existing issue still work.',
            trailing: Switch(
              key: const ValueKey('reports-paused-switch'),
              value: draft.reportsPaused,
              onChanged: isSaving
                  ? null
                  : (v) => onUpdate((d) => d.copyWith(reportsPaused: v)),
            ),
          ),
          if (draft.reportsPaused)
            _SettingsDisclosure(
              id: 'reports-paused',
              label: 'Message for citizens',
              summary: _preview(draft.reportsPausedMessage, 'Default message'),
              children: [
                _MaintenanceMessageField(
                  fieldKey: const ValueKey('reports-paused-message-field'),
                  label: 'Message for citizens',
                  hint: 'Shown on the report form while new reports are paused',
                  maxLength: SystemSettingsData.reportsPausedMessageMax,
                  value: draft.reportsPausedMessage,
                  enabled: !isSaving,
                  onChanged: (v) =>
                      onUpdate((d) => d.copyWith(reportsPausedMessage: v)),
                ),
              ],
            ),
        ],
      ],
    );
    final security = _SystemPreferencesSection(
      title: 'Security & access',
      icon: AppIcons.shield,
      children: [
        _SystemPreferenceRow(
          label: 'Session timeout',
          description: 'Signs people out after this long with no activity.',
          trailing: _InlineDropdown(
            value: draft.sessionTimeout,
            options: kSessionTimeoutOptions,
            onChanged: isSaving
                ? null
                : (v) => onUpdate((d) => d.copyWith(sessionTimeout: v)),
          ),
        ),
        _SystemPreferenceRow(
          label: 'Audit logging',
          description: 'Keeps a record of what admins change.',
          trailing: Switch(
            value: draft.auditLogging,
            onChanged: isSaving
                ? null
                : (v) => onUpdate((d) => d.copyWith(auditLogging: v)),
          ),
        ),
        _SystemPreferenceRow(
          label: 'Allow new account creation',
          description: 'Turn off to stop admins creating staff accounts.',
          trailing: Switch(
            value: draft.allowNewAccountCreation,
            onChanged: isSaving
                ? null
                : (v) =>
                      onUpdate((d) => d.copyWith(allowNewAccountCreation: v)),
          ),
        ),
        if (draft.signupsPausedSupported)
          _SystemPreferenceRow(
            label: 'Pause new sign-ups',
            description: 'Stops new citizen accounts until you turn it off.',
            badge: const ProfileInfoButton(
              title: 'Pause new sign-ups',
              message:
                  'Stops new citizen accounts and new guest sessions, for a bot wave or while you look into something.',
              items: [
                'Everyone who already has an account, guests included, keeps signing in and reporting.',
                'No sign-up text messages are sent while it is on.',
                'Staff accounts follow Allow new account creation instead.',
              ],
            ),
            trailing: Switch(
              key: const ValueKey('signups-paused-switch'),
              value: draft.signupsPaused,
              onChanged: isSaving
                  ? null
                  : (v) => onUpdate((d) => d.copyWith(signupsPaused: v)),
            ),
          ),
        if (draft.minAppVersionSupported)
          _SettingsDisclosure(
            id: 'min-app-version',
            label: 'Minimum app version',
            summary: draft.minAppVersion.trim().isEmpty
                ? 'No minimum'
                : draft.minAppVersion.trim(),
            info: const ProfileInfoButton(
              title: 'Minimum app version',
              message:
                  'Phones running an older CivicVoice app are asked to update before they can sign in or send reports. Drafts stay on the phone. The web is never blocked. Leave it empty for no minimum.',
            ),
            forceOpen: minAppVersionError(draft.minAppVersion) != null,
            children: [
              _MinAppVersionField(
                value: draft.minAppVersion,
                enabled: !isSaving,
                onChanged: (v) => onUpdate((d) => d.copyWith(minAppVersion: v)),
              ),
            ],
          ),
      ],
    );
    final service = _SystemPreferencesSection(
      title: 'Report photos',
      icon: AppIcons.camera,
      children: [
        if (draft.evidenceLimitsSupported) ...[
          _SystemPreferenceRow(
            label: 'Photos per report',
            description: 'Most photos a citizen can attach to one report.',
            badge: const ProfileInfoButton(
              title: 'Report photos',
              message:
                  'Lower these to save storage and data. They apply to new uploads only.',
              items: [
                'Citizens still need at least two photos per report.',
                'The size limit also applies to completion photos from maintenance teams.',
                'Reports already sent keep their photos.',
              ],
            ),
            trailing: AppDropdownField<int>(
              key: const ValueKey('max-report-photos'),
              hint: '',
              value: draft.maxReportPhotos,
              expanded: false,
              items: [
                for (final count in kReportPhotoCountOptions)
                  AppDropdownItem(value: count, label: 'Up to $count'),
              ],
              onChanged: isSaving
                  ? null
                  : (v) {
                      if (v != null) {
                        onUpdate((d) => d.copyWith(maxReportPhotos: v));
                      }
                    },
            ),
          ),
          _SystemPreferenceRow(
            label: 'Largest photo',
            description: 'Photos bigger than this are refused.',
            trailing: AppDropdownField<int>(
              key: const ValueKey('max-photo-size'),
              hint: '',
              value: draft.maxPhotoSizeMb,
              expanded: false,
              items: [
                for (final size in kPhotoSizeMbOptions)
                  AppDropdownItem(value: size, label: '$size MB'),
              ],
              onChanged: isSaving
                  ? null
                  : (v) {
                      if (v != null) {
                        onUpdate((d) => d.copyWith(maxPhotoSizeMb: v));
                      }
                    },
            ),
          ),
        ],
      ],
    );

    final support = _SystemPreferencesSection(
      title: 'Support contact',
      icon: AppIcons.email,
      children: [
        _SettingsDisclosure(
          id: 'support',
          label: 'Shown on the maintenance page',
          summary: [
            draft.supportEmail.trim(),
            draft.supportPhone.trim(),
          ].where((v) => v.isNotEmpty).join('\n').ifEmpty('No contact set'),
          info: const ProfileInfoButton(
            title: 'Support contact',
            message:
                'Shown on the maintenance page so people know who to reach while CivicVoice is down.',
            items: [
              'Anyone can see it, so use a shared support address and line, not a personal one.',
              'Leave both empty to show no contact.',
              'A help screen with these details comes after launch.',
            ],
          ),
          forceOpen:
              supportEmailError(draft.supportEmail) != null ||
              supportPhoneError(draft.supportPhone) != null,
          children: [
            _SupportContactField(
              fieldKey: const ValueKey('support-email-field'),
              label: 'Support email',
              hint: 'help@example.com',
              keyboardType: TextInputType.emailAddress,
              maxLength: SystemSettingsData.supportEmailMax,
              error: supportEmailError,
              value: draft.supportEmail,
              enabled: !isSaving,
              onChanged: (v) => onUpdate((d) => d.copyWith(supportEmail: v)),
            ),
            _SupportContactField(
              fieldKey: const ValueKey('support-phone-field'),
              label: 'Support phone',
              hint: '+233 30 000 0000',
              keyboardType: TextInputType.phone,
              maxLength: SystemSettingsData.supportPhoneMax,
              error: supportPhoneError,
              value: draft.supportPhone,
              enabled: !isSaving,
              onChanged: (v) => onUpdate((d) => d.copyWith(supportPhone: v)),
            ),
          ],
        ),
      ],
    );
    final sections = [
      _SettingsSectionEntry(
        id: 'availability',
        title: 'Availability',
        icon: AppIcons.cloud,
        summary: _availabilitySummary(draft),
        changed: _availabilityChanged(original, draft),
        section: general,
      ),
      _SettingsSectionEntry(
        id: 'access',
        title: 'Security & access',
        icon: AppIcons.shield,
        summary: _accessSummary(draft),
        changed: _accessChanged(original, draft),
        section: security,
      ),
      if (draft.evidenceLimitsSupported)
        _SettingsSectionEntry(
          id: 'photos',
          title: 'Report photos',
          icon: AppIcons.camera,
          summary:
              'Up to ${draft.maxReportPhotos} photos, ${draft.maxPhotoSizeMb} MB each',
          changed:
              original.maxReportPhotos != draft.maxReportPhotos ||
              original.maxPhotoSizeMb != draft.maxPhotoSizeMb,
          section: service,
        ),
      if (draft.supportContactSupported)
        _SettingsSectionEntry(
          id: 'support',
          title: 'Support contact',
          icon: AppIcons.email,
          summary: draft.supportEmail.trim().isNotEmpty
              ? draft.supportEmail.trim()
              : draft.supportPhone.trim().isNotEmpty
              ? draft.supportPhone.trim()
              : 'No contact set',
          changed:
              original.supportEmail != draft.supportEmail ||
              original.supportPhone != draft.supportPhone,
          section: support,
        ),
    ];

    final showActions = dirty || isSaving;
    final scroll = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        chromeInset.top + AppSpacing.md,
        AppSpacing.md,
        showActions ? AppSpacing.lg : chromeInset.bottom + AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          switch (saveState) {
            SystemSettingsSaveState.saved => const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
              child: _Banner(
                icon: AppIcons.success,
                color: AppColors.statusResolved,
                title: 'Configuration saved',
                message: 'System settings were updated successfully.',
              ),
            ),
            SystemSettingsSaveState.failed => const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
              child: _Banner(
                icon: AppIcons.warning,
                color: AppColors.error,
                title: 'Update Failed',
                message:
                    'The save could not be confirmed. Reload settings before trying again.',
              ),
            ),
            _ => const SizedBox.shrink(),
          },
          if (showStaleSettings)
            const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.sm),
              child: _SettingsStaleNotice(),
            ),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= adminSettingsSplitWidth) {
                return _SettingsSplit(
                  key: const ValueKey('admin-settings-split'),
                  sections: sections,
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < sections.length; i++) ...[
                    if (i > 0) const SizedBox(height: AppSpacing.lg),
                    sections[i].section,
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
    // The save bar stays in view above the bottom nav while there are
    // unsaved changes. The scroll view keeps its place in the tree so open
    // rows and typed text survive the first change.
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(child: scroll),
        if (showActions)
          DecoratedBox(
            key: const ValueKey('settings-actions'),
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border(top: BorderSide(color: scheme.outlineVariant)),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                chromeInset.bottom + AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: isSaving ? null : onReset,
                      child: const Text('Reset Changes'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton(
                      onPressed: isSaving || invalidWindow || invalidVersion
                          ? null
                          : onSave,
                      child: BusyLabel(
                        busy: isSaving,
                        busyLabel: 'Saving settings',
                        child: const Text('Save Changes'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

String _preview(String text, String empty) {
  final value = text.trim();
  if (value.isEmpty) return empty;
  return value.length > 60 ? '${value.substring(0, 57)}...' : value;
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

/// A row that shows a one-line summary and opens to its fields, so each
/// section reads at a glance. It stays open while a field in it has an error.
class _SettingsDisclosure extends StatefulWidget {
  const _SettingsDisclosure({
    required this.id,
    required this.label,
    required this.summary,
    required this.children,
    this.info,
    this.forceOpen = false,
  });

  final String id;
  final String label;
  final String summary;
  final List<Widget> children;
  final Widget? info;
  final bool forceOpen;

  @override
  State<_SettingsDisclosure> createState() => _SettingsDisclosureState();
}

class _SettingsDisclosureState extends State<_SettingsDisclosure> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final expanded = _open || widget.forceOpen;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 220);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                expanded: expanded,
                child: InkWell(
                  key: ValueKey('settings-more-${widget.id}'),
                  onTap: () => setState(() => _open = !expanded),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.md,
                      widget.info == null ? AppSpacing.md : AppSpacing.xs,
                      AppSpacing.md,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.label,
                                style: theme.textTheme.bodyLarge,
                              ),
                              const SizedBox(height: 2),
                              // Each summary line that holds one long word,
                              // such as an email, ends in "…" instead of
                              // breaking mid-word.
                              for (final line in widget.summary.split('\n'))
                                Text(
                                  line,
                                  maxLines: line.contains(' ') ? null : 1,
                                  overflow: line.contains(' ')
                                      ? null
                                      : TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        AnimatedRotation(
                          turns: expanded ? 0.25 : 0,
                          duration: duration,
                          child: Icon(
                            AppIcons.chevronRight,
                            size: AppIconSize.sm,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (widget.info != null)
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: widget.info,
              ),
          ],
        ),
        ClipRect(
          child: AnimatedSize(
            duration: duration,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: expanded
                ? Column(
                    key: ValueKey('settings-open-more-${widget.id}'),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    // A little room on top so a field's floating label is not
                    // cut off by the clip, which large text makes taller.
                    children: [
                      const SizedBox(height: AppSpacing.sm),
                      ...widget.children,
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ),
      ],
    );
  }
}

String _availabilitySummary(SystemSettingsData d) {
  final parts = <String>[
    if (d.maintenanceSupported)
      d.maintenanceMode
          ? 'Maintenance on'
          : d.hasMaintenanceWindow
          ? 'Maintenance planned'
          : 'Maintenance off',
    if (d.reportsPaused) 'New reports paused',
    if (d.announcementMessage.trim().isNotEmpty) 'Announcement up',
  ];
  return parts.isEmpty ? 'Everything is open' : parts.join(' · ');
}

bool _availabilityChanged(SystemSettingsData a, SystemSettingsData b) =>
    a.maintenanceMode != b.maintenanceMode ||
    a.maintenanceMessage != b.maintenanceMessage ||
    !a.sameMaintenanceWindow(b) ||
    a.reportsPaused != b.reportsPaused ||
    a.reportsPausedMessage != b.reportsPausedMessage ||
    a.announcementMessage != b.announcementMessage ||
    a.sendAnnouncementPush != b.sendAnnouncementPush;

String _accessSummary(SystemSettingsData d) => [
  if (!d.allowNewAccountCreation) 'Staff accounts frozen',
  if (d.signupsPaused) 'Sign-ups paused',
  'Sign-out after ${d.sessionTimeout}',
].join(' · ');

bool _accessChanged(SystemSettingsData a, SystemSettingsData b) =>
    a.allowNewAccountCreation != b.allowNewAccountCreation ||
    a.signupsPaused != b.signupsPaused ||
    a.sessionTimeout != b.sessionTimeout ||
    a.auditLogging != b.auditLogging ||
    a.minAppVersion != b.minAppVersion;

/// One group of settings: its place in the desktop list and its card.
class _SettingsSectionEntry {
  const _SettingsSectionEntry({
    required this.id,
    required this.title,
    required this.icon,
    required this.summary,
    required this.changed,
    required this.section,
  });

  final String id;
  final String title;
  final IconData icon;
  final String summary;
  final bool changed;
  final Widget section;
}

/// Wide windows: the section list beside the open section, as in the other
/// Admin list + detail screens. Unsaved changes stay in the shared draft
/// when switching sections.
class _SettingsSplit extends StatefulWidget {
  const _SettingsSplit({super.key, required this.sections});

  final List<_SettingsSectionEntry> sections;

  @override
  State<_SettingsSplit> createState() => _SettingsSplitState();
}

class _SettingsSplitState extends State<_SettingsSplit> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final sections = widget.sections;
    final open = sections.firstWhere(
      (s) => s.id == _selected,
      orElse: () => sections.first,
    );
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 320,
          child: Material(
            key: const ValueKey('settings-section-list'),
            color: theme.colorScheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: semantic.glassBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: Column(
                children: [
                  for (final section in sections)
                    _SettingsSectionTile(
                      entry: section,
                      selected: section.id == open.id,
                      onTap: () => setState(() => _selected = section.id),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        Expanded(
          child: Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: KeyedSubtree(
                key: ValueKey('settings-open-${open.id}'),
                child: open.section,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SettingsSectionTile extends StatelessWidget {
  const _SettingsSectionTile({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final _SettingsSectionEntry entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final primary = theme.colorScheme.primary;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? primary.withValues(alpha: 0.08) : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected
                ? primary.withValues(alpha: 0.45)
                : Colors.transparent,
          ),
        ),
        child: InkWell(
          key: ValueKey('settings-section-${entry.id}'),
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(entry.icon, size: 16, color: semantic.actionText),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.title, style: theme.textTheme.titleSmall),
                      Text(
                        entry.summary,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (entry.changed)
                  Padding(
                    padding: const EdgeInsets.only(left: AppSpacing.xs),
                    child: Semantics(
                      label: 'Unsaved changes',
                      child: Container(
                        key: ValueKey('settings-unsaved-${entry.id}'),
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.warning,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  AppIcons.chevronRight,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UnavailableSystemSettings extends StatelessWidget {
  const _UnavailableSystemSettings({this.onRetry});

  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    final retry = onRetry;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AdminScaffold.contentPadding(context).top + AppSpacing.md,
        AppSpacing.md,
        AdminScaffold.contentPadding(context).bottom + AppSpacing.md,
      ),
      child: AppStateMessage(
        icon: AppIcons.offline,
        badgeColor: AppColors.error,
        title: 'System settings unavailable',
        message:
            'Settings are unavailable until an authorized server snapshot is supplied.',
        primaryActionLabel: onRetry == null ? null : 'Retry',
        onPrimaryAction: retry == null ? null : () => retry(),
        primaryActionColor: AppColors.error,
        bordered: true,
      ),
    );
  }
}

class _SettingsStaleNotice extends StatelessWidget {
  const _SettingsStaleNotice();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Settings may be stale',
    child: Text(
      'The latest settings could not be refreshed. Showing the last confirmed server snapshot.',
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class _SystemPreferencesSection extends StatelessWidget {
  const _SystemPreferencesSection({
    required this.title,
    required this.icon,
    required this.children,
  });
  final String title;
  final IconData icon;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Icon(icon, size: 16, color: AppSemanticColors.of(context).actionText),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      Material(
        key: ValueKey('settings-card-$title'),
        color: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppSemanticColors.of(context).glassBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              children[i],
            ],
          ],
        ),
      ),
    ],
  );
}

class _SystemPreferenceRow extends StatelessWidget {
  const _SystemPreferenceRow({
    required this.label,
    required this.trailing,
    this.description,
    this.badge,
  });

  final String label;
  final Widget trailing;
  final String? description;
  final Widget? badge;

  Widget _labels(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // The badge (usually the info button) stays beside the label, so large
      // text wraps the words instead of leaving the badge alone on a line.
      Row(
        children: [
          Flexible(
            child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
          ),
          if (badge != null) ...[const SizedBox(width: AppSpacing.xs), badge!],
        ],
      ),
      if (description != null) ...[
        const SizedBox(height: 2),
        Text(
          description!,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: LayoutBuilder(
      builder: (context, constraints) {
        // A dropdown moves under its label when the row is too narrow for
        // both, as with large text on a phone. Switches stay beside it.
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final stack = trailing is! Switch && constraints.maxWidth < 300 * scale;
        if (stack) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _labels(context),
              const SizedBox(height: AppSpacing.sm),
              trailing,
            ],
          );
        }
        return _row(context);
      },
    ),
  );

  Widget _row(BuildContext context) => Row(
    crossAxisAlignment: description == null
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.start,
    children: [
      Expanded(child: _labels(context)),
      const SizedBox(width: AppSpacing.sm),
      trailing,
    ],
  );
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: AppComponentRadius.card,
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: AppIconSize.md),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleSmall?.copyWith(color: color),
                ),
                Text(message, style: textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineDropdown extends StatelessWidget {
  const _InlineDropdown({
    required this.value,
    required this.options,
    this.onChanged,
  });

  final String value;
  final List<String> options;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    // expanded: false — hugs whatever the selected value actually needs
    // ("English", "Daily") instead of stretching to fill the row, which
    // used to turn every short value into an oversized pill with dead
    // space before the chevron.
    return AppDropdownField<String>(
      hint: '',
      value: value,
      expanded: false,
      items: [
        for (final option in options)
          AppDropdownItem(value: option, label: option),
      ],
      onChanged: onChanged == null
          ? null
          : (selected) {
              if (selected != null) onChanged!(selected);
            },
    );
  }
}

// ---------------------------------------------------------------------------
// Loading skeleton
// ---------------------------------------------------------------------------

class _LoadingSkeleton extends StatefulWidget {
  const _LoadingSkeleton();

  @override
  State<_LoadingSkeleton> createState() => _LoadingSkeletonState();
}

class _LoadingSkeletonState extends State<_LoadingSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainer;
    final highlight = Theme.of(context).colorScheme.surfaceContainerLow;
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final chromeInset = AdminScaffold.contentPadding(context);

    Widget block({double? width, double height = 16, double? radius}) {
      return AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              color: Color.lerp(
                base,
                highlight,
                reduceMotion ? 0.5 : _controller.value,
              ),
              borderRadius: BorderRadius.circular(radius ?? 4),
            ),
          );
        },
      );
    }

    Widget rowBlock() => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                block(height: 14, width: 140),
                const SizedBox(height: AppSpacing.xs),
                block(height: 12, width: 200),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          block(width: 70, height: 28, radius: 14),
        ],
      ),
    );

    Widget sectionBlock() => Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: AppComponentRadius.card,
      ),
      child: Column(children: [rowBlock(), rowBlock()]),
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        chromeInset.top + AppSpacing.md,
        AppSpacing.md,
        chromeInset.bottom + AppSpacing.xl,
      ),
      children: [
        block(height: 16, width: 180),
        const SizedBox(height: AppSpacing.sm),
        sectionBlock(),
        const SizedBox(height: AppSpacing.lg),
        block(height: 16, width: 180),
        const SizedBox(height: AppSpacing.sm),
        sectionBlock(),
        const SizedBox(height: AppSpacing.lg),
        block(height: 16, width: 180),
        const SizedBox(height: AppSpacing.sm),
        sectionBlock(),
      ],
    );
  }
}
