import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../core/widgets/steady_keyboard.dart';
import '../../../models/report_status.dart';
import '../../../utils/report_deadline.dart';
import '../../../utils/report_steps.dart';
import '../../../widgets/app_message.dart';
import '../../../widgets/civic_bottom_sheet.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/deadline_field.dart';
import '../../../widgets/report_deadline_card.dart';
import '../../../widgets/report_detail.dart';
import '../../../widgets/report_rows.dart';
import '../../admin/services/admin_maintenance_team_directory.dart';
import '../services/municipal_report_directory.dart';
import '../services/share_report.dart';
import '../widgets/municipal_record.dart';

enum MunicipalReportProgressViewState {
  loading,
  loaded,
  approved,
  sentBack,
  offline,
}

/// An assigned report, for the officer (Figma 58:1254). There is only
/// something to decide once the team has sent its work in.
class MunicipalReportProgressScreen extends StatefulWidget {
  const MunicipalReportProgressScreen({
    super.key,
    this.referenceId = 'REQ-8421',
    this.status = ReportStatus.inProgress,
    this.initialState = MunicipalReportProgressViewState.loaded,
    this.onBack,
    this.onBackToActive,
    this.onOpenClosed,
    this.onChangeTeam,
    this.onOpenReview,
  });

  final String referenceId;
  final ReportStatus status;
  final MunicipalReportProgressViewState initialState;

  /// The header's arrow: to the page this one was opened from.
  final VoidCallback? onBack;

  /// To the Active Reports list, wherever this page was opened from.
  final VoidCallback? onBackToActive;

  /// Opens the closed report, when it closed while this page was open.
  final VoidCallback? onOpenClosed;

  /// Opens the teams, to move the job to another one.
  final VoidCallback? onChangeTeam;

  /// Opens the review page, once the report is back in review.
  final VoidCallback? onOpenReview;

  @override
  State<MunicipalReportProgressScreen> createState() =>
      _MunicipalReportProgressScreenState();
}

class _MunicipalReportProgressScreenState
    extends State<MunicipalReportProgressScreen>
    with MunicipalRecord<MunicipalReportProgressScreen> {
  late MunicipalReportProgressViewState _state = widget.initialState;
  _Saving _saving = _Saving.nothing;
  bool _asking = false;
  bool _missing = false;
  String? _error;
  _SendBackDecision _sendBackDraft = (reason: '', deadline: DeadlinePick.none);
  String _sentReason = '';

  /// The approval went out. If its answer is lost on the way, the report
  /// comes back closed, and the officer still gets their "Report resolved".
  bool _approvalSent = false;

  @override
  String get referenceId => widget.referenceId;
  @override
  ReportStatus get openedStatus => widget.status;

  bool get _pending => report.status == ReportStatus.pendingApproval;

  bool get _usable =>
      _state == MunicipalReportProgressViewState.loaded &&
      _saving == _Saving.nothing &&
      _error == null;

  /// Work without a note or a photo can only go back to the team.
  bool get _hasEvidence =>
      (report.resolutionNotes?.trim().isNotEmpty ?? false) &&
      report.resolutionPhotoUrls.isNotEmpty;

  /// The API lets only the reviewing officer change the team or the deadline,
  /// and only while the team has the job.
  bool get _canMove =>
      (report.reviewedByCurrentUser || !live) &&
      (report.status == ReportStatus.assigned ||
          report.status == ReportStatus.inProgress);

  bool get _canChangeDeadline =>
      _usable &&
      report.deadline != null &&
      report.reviewedByCurrentUser &&
      _canMove;

  /// One question at a time, however fast someone taps.
  Future<T?> _ask<T>(Future<T?> Function() question) async {
    if (_asking) return null;
    _asking = true;
    try {
      return await question();
    } finally {
      _asking = false;
    }
  }

  Future<void> _write(
    _Saving kind,
    Future<void> Function() write,
    VoidCallback after,
  ) async {
    if (!_usable) return;
    setState(() => _saving = kind);
    try {
      await write();
      if (!mounted) return;
      setState(() => _saving = _Saving.nothing);
      after();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = _Saving.nothing;
        _error = refusedMessage(error) ?? ReportNotSavedCard.unconfirmed;
      });
    }
  }

  Future<void> _approve() async {
    final sure = await _ask(
      () => showConfirmDialog(
        context,
        title: 'Approve this work?',
        message:
            "Report $referenceId will close as resolved. It can't be sent "
            'back after that.',
        confirmLabel: 'Approve & close',
      ),
    );
    if (!mounted || sure != true || !_usable) return;
    _approvalSent = true;
    await _write(
      _Saving.approval,
      () => MunicipalReportDirectory.instance.approveCompletion(referenceId),
      () => setState(() => _state = MunicipalReportProgressViewState.approved),
    );
  }

  Future<void> _sendBack() async {
    final decision = await _ask(
      () => showCivicBottomSheet<_SendBackDecision>(
        context: context,
        isScrollControlled: true,
        form: true,
        builder: (_) =>
            _SendBackForm(initial: _sendBackDraft, deadline: report.deadline),
      ),
    );
    if (!mounted || decision == null) return;
    // Kept, so a failed send doesn't cost them the text.
    _sendBackDraft = decision;
    await _write(
      _Saving.sendBack,
      () => MunicipalReportDirectory.instance.sendBackCompletion(
        referenceId,
        decision.reason,
        dueAt: decision.deadline.dueAt(),
      ),
      () => setState(() {
        _sentReason = decision.reason;
        _state = MunicipalReportProgressViewState.sentBack;
      }),
    );
  }

  Future<void> _changeDeadline() async {
    if (!_canChangeDeadline) return;
    final change = await _ask(
      () => showChangeDeadlineSheet(context, current: report.deadline?.dueAt),
    );
    if (!mounted || change == null) return;
    await _write(
      _Saving.deadline,
      () => MunicipalReportDirectory.instance.setDeadline(
        referenceId,
        change.dueAt,
      ),
      () => showAppMessage(
        context,
        change.dueAt == null ? 'Deadline removed.' : 'Deadline saved.',
        tone: AppMessageTone.success,
      ),
    );
  }

  Future<void> _takeBack() async {
    final team = report.teamName ?? 'The team';
    final sure = await _ask(
      () => showConfirmDialog(
        context,
        title: 'Take this report back?',
        message:
            '$team is told to stop and its progress is cleared. The report '
            'returns to review, where you can assign it again or reject it.',
        confirmLabel: 'Take back',
      ),
    );
    if (!mounted || sure != true) return;
    await _write(
      _Saving.takeBack,
      () => MunicipalReportDirectory.instance.takeBackOnServer(referenceId),
      () => widget.onOpenReview?.call(),
    );
  }

  Future<void> _reload() async {
    try {
      await MunicipalReportDirectory.instance.refresh();
      if (!mounted) return;
      setState(() {
        _missing =
            MunicipalReportDirectory.instance.byReferenceId(referenceId) ==
            null;
        _error = null;
        _state = MunicipalReportProgressViewState.loaded;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _state = MunicipalReportProgressViewState.offline);
      }
    }
  }

  Widget? get _view {
    if (_missing) {
      return ReportStateView(
        icon: AppIcons.empty,
        title: 'Report not found',
        message: 'It may have been removed or moved to another assembly.',
        actionLabel: 'Back to active reports',
        onAction: widget.onBackToActive,
      );
    }
    final approved =
        _approvalSent &&
        _state == MunicipalReportProgressViewState.loaded &&
        report.status == ReportStatus.resolved;
    switch (approved ? MunicipalReportProgressViewState.approved : _state) {
      case MunicipalReportProgressViewState.loading:
        return const GhanaLoadingIndicator();
      case MunicipalReportProgressViewState.approved:
        return ReportDone(
          title: 'Report resolved',
          message: 'The reporter has been told.',
          reference: 'Report $referenceId',
          actions: [
            ReportAction(
              'Share',
              style: ReportActionStyle.secondary,
              onPressed: () => shareReport(context, report),
            ),
            ReportAction(
              'Back to active reports',
              onPressed: widget.onBackToActive,
            ),
          ],
        );
      case MunicipalReportProgressViewState.sentBack:
        final teamId = report.assignedTeamId;
        final team = teamId == null
            ? null
            : MaintenanceTeamDirectory.instance.teamById(teamId);
        return ReportDone(
          icon: AppIcons.statusSentBack,
          title: 'Sent back to ${report.teamName ?? 'the team'}',
          message: 'It is In Progress again, and the team has your reason.',
          reference: 'Report $referenceId',
          actions: [
            ReportAction(
              'Back to active reports',
              onPressed: widget.onBackToActive,
            ),
          ],
          children: [
            PaneCard(
              icon: AppIcons.statusSentBack,
              title: 'What needs to change',
              children: [
                Text(
                  _sentReason.isEmpty
                      ? report.sendBackReason ?? ''
                      : _sentReason,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
            if (team?.leadName != null)
              ReportTeamCard(
                team: report.teamName,
                person: team!.leadName,
                phone: team.leadPhone,
                role: 'Team lead',
              ),
          ],
        );
      default:
        // Taken back, here or on another device.
        if (live &&
            _saving == _Saving.nothing &&
            (report.status == ReportStatus.submitted ||
                report.status == ReportStatus.underReview)) {
          return ReportStateView(
            icon: AppIcons.statusUnderReview,
            title: 'This report is back in review',
            message: 'No team has it now.',
            actionLabel: 'Open the report',
            onAction: widget.onOpenReview,
          );
        }
        return !report.status.isClosed
            ? null
            : ReportDone(
                title: 'This report is closed',
                actions: [
                  ReportAction(
                    'See how it closed',
                    style: ReportActionStyle.secondary,
                    onPressed: widget.onOpenClosed,
                  ),
                  ReportAction(
                    'Back to active reports',
                    onPressed: widget.onBackToActive,
                  ),
                ],
              );
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = splitCompletionPhotos(
      report.resolutionPhotoUrls,
      report.sendBackCount,
      report.lastCompletionPhotoCount,
    );
    final earlier = _pending ? photos.earlier : report.resolutionPhotoUrls;
    final earlierNotes = _pending ? null : report.resolutionNotes;
    final theme = Theme.of(context);
    Widget words(String text) => Text(text, style: theme.textTheme.bodyMedium);
    final problem = report.maintenanceFailureNotes?.trim() ?? '';
    final returned = report.sendBackReason?.trim() ?? '';
    return ReportPage(
      title: 'Report $referenceId',
      onBack: widget.onBack,
      state: _view,
      main: [
        if (_state == MunicipalReportProgressViewState.offline)
          const ReportOfflineNotice(),
        ReportHead.of(report),
        if (_error != null)
          ReportNotSavedCard(message: _error!, onReload: _reload),
        if (_pending)
          FinishedWorkCard(
            title: 'Finished work',
            info:
                'The maintenance team adds this evidence. You approve it or '
                'send it back.',
            notes: report.resolutionNotes,
            before: report.photoUrls.firstOrNull,
            photos: photos.current,
          ),
        if (problem.isNotEmpty)
          PaneCard(
            icon: AppIcons.warning,
            title: 'Problem on site',
            children: [words(problem)],
          ),
        if (returned.isNotEmpty)
          PaneCard(
            icon: AppIcons.statusSentBack,
            title: 'Sent back to the team',
            children: [words(returned)],
          ),
        if (ReportTeamCard.show(report.teamName, report.maintenanceContactName))
          ReportTeamCard(
            team: report.teamName,
            person: report.maintenanceContactName,
            phone: report.maintenanceContactPhone,
            actions: !_canMove
                ? const []
                : [
                    for (final (label, action) in [
                      ('Take back', _takeBack),
                      ('Change team', widget.onChangeTeam),
                    ])
                      PressScale(
                        child: OutlinedButton(
                          onPressed: _usable ? action : null,
                          child: Text(label),
                        ),
                      ),
                  ],
          ),
        if (report.deadline != null)
          ReportDeadlineCard(
            deadline: report.deadline!,
            onChange: _canChangeDeadline ? _changeDeadline : null,
          ),
        ReportJourney(
          percent: report.progressPercent,
          steps: reportSteps(
            status: report.status,
            times: report.stageTimes,
            note: _pending ? null : report.progressNotes,
          ),
          updatedAt: report.updatedAt,
          historyId: report.apiId,
          reloadKey: (report.status, report.updatedAt),
        ),
      ],
      side: [
        ReportPhotosCard(report.photoUrls),
        ReportPlaceCard(
          place: report.locationLabel,
          latitude: report.latitude,
          longitude: report.longitude,
        ),
        if (earlier.isNotEmpty || (earlierNotes?.trim().isNotEmpty ?? false))
          FinishedWorkCard(
            title: 'Earlier submission',
            notes: earlierNotes,
            photos: earlier,
          ),
        if (report.reviewerName != null)
          PaneCard(
            icon: AppIcons.municipalOfficer,
            title: 'Reviewing officer',
            children: [
              PanePerson(
                name: report.reviewerName!,
                phone: report.reviewerPhone,
              ),
            ],
          ),
      ],
      note: _pending && !_hasEvidence
          ? 'The note or the photos are missing, so this can only be sent back.'
          : null,
      actions: !_pending
          ? const []
          : [
              ReportAction(
                'Send back',
                style: ReportActionStyle.secondary,
                busy: _saving == _Saving.sendBack,
                busyLabel: 'Sending back',
                onPressed: _usable ? _sendBack : null,
              ),
              ReportAction(
                'Approve & close',
                busy: _saving == _Saving.approval,
                busyLabel: 'Closing report',
                onPressed: _usable && _hasEvidence ? _approve : null,
              ),
            ],
    );
  }
}

enum _Saving { nothing, approval, sendBack, deadline, takeBack }

typedef _SendBackDecision = ({String reason, DeadlinePick deadline});

/// Returning work without saying what was wrong costs the team another trip,
/// so the reason is required.
class _SendBackForm extends StatefulWidget {
  const _SendBackForm({required this.initial, required this.deadline});

  final _SendBackDecision initial;

  /// The report's deadline, or null when the API sends none: the field is
  /// left out.
  final ReportDeadline? deadline;

  @override
  State<_SendBackForm> createState() => _SendBackFormState();
}

class _SendBackFormState extends State<_SendBackForm> {
  late final _reason = TextEditingController(text: widget.initial.reason);
  late DeadlinePick _deadline = widget.initial.deadline;

  /// What happens to a deadline that is set when the officer picks no new one.
  String? get _keptNote {
    final dueAt = widget.deadline?.dueAt;
    if (dueAt == null) return null;
    return dueAt.isAfter(DateTime.now())
        ? 'Stays ${formatDeadline(dueAt)}'
        : 'The deadline passed on ${formatDeadline(dueAt)}. The job goes back as overdue.';
  }

  @override
  void initState() {
    super.initState();
    _reason.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reason = _reason.text.trim();
    return KeyboardPadding(
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Send back to the team?',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'The report returns to In Progress.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _reason,
                minLines: 3,
                maxLines: 5,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'What needs to change',
                ),
              ),
              if (widget.deadline != null) ...[
                const SizedBox(height: AppSpacing.sm),
                DeadlineField(
                  label: 'New deadline (optional)',
                  noneLabel: _keptNote == null ? null : 'Keep current',
                  note: _keptNote,
                  value: _deadline,
                  onChanged: (value) => setState(() => _deadline = value),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: AppSpacing.sm,
                overflowSpacing: AppSpacing.sm,
                children: [
                  PressScale(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  PressScale(
                    child: FilledButton(
                      onPressed: reason.isEmpty || !_deadline.ready()
                          ? null
                          : () => Navigator.of(
                              context,
                            ).pop((reason: reason, deadline: _deadline)),
                      child: const Text('Send back'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
