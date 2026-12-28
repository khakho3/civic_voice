import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../models/report_status.dart';
import '../../../utils/report_steps.dart';
import '../../../utils/report_text.dart';
import '../../../widgets/report_detail.dart';
import '../../../widgets/gideon.dart';
import '../../../widgets/report_rows.dart';
import '../models/verification_data.dart';
import '../services/municipal_report_directory.dart';
import '../services/municipal_session.dart';
import '../widgets/municipal_record.dart';
import '../widgets/reject_report_sheet.dart';

enum MunicipalVerificationViewState {
  loading,
  loaded,
  rejected,
  error,
  offline,
  permissionDenied,
  disabled,
}

/// The checks an officer makes before a team gets the report (Figma 58:726).
/// They can be saved half done; ticks not saved yet survive leaving the page.
class MunicipalVerificationScreen extends StatefulWidget {
  const MunicipalVerificationScreen({
    super.key,
    this.referenceId = 'REQ-8421',
    this.status = ReportStatus.underReview,
    this.initialState = MunicipalVerificationViewState.loaded,
    this.onBack,
    this.onBackToInbox,
    this.onBackToReport,
    this.onAssignTeam,
  });

  final String referenceId;
  final ReportStatus status;
  final MunicipalVerificationViewState initialState;

  /// To the report.
  final VoidCallback? onBack;
  final VoidCallback? onBackToInbox;

  /// To the report as it stands now, once it was rejected here.
  final VoidCallback? onBackToReport;
  final VoidCallback? onAssignTeam;

  @override
  State<MunicipalVerificationScreen> createState() =>
      _MunicipalVerificationScreenState();
}

class _MunicipalVerificationScreenState
    extends State<MunicipalVerificationScreen>
    with MunicipalRecord<MunicipalVerificationScreen> {
  late MunicipalVerificationViewState _state = widget.initialState;
  late final Set<int> _checked;
  _Saving _saving = _Saving.nothing;
  String? _error;
  RejectDecision? _decision;

  @override
  String get referenceId => widget.referenceId;
  @override
  ReportStatus get openedStatus => widget.status;

  Set<int> get _savedChecks => {
    for (final (index, key) in reportVerificationKeys.indexed)
      if (report.verificationChecklist?[key] == true) index,
  };

  int get _requiredDone =>
      _checked.where((index) => index < requiredVerificationChecks).length;

  /// What the server had when the ticks were last taken from it.
  late Set<int> _known = _savedChecks;

  bool get _dirty => !setEquals(_checked, _savedChecks);

  /// Ticks saved on another device show here too, unless some made here
  /// aren't saved yet.
  @override
  void reportChanged() {
    final saved = _savedChecks;
    if (setEquals(_checked, _known)) {
      _checked
        ..clear()
        ..addAll(saved);
    }
    _known = saved;
  }

  bool get _usable =>
      _state == MunicipalVerificationViewState.loaded &&
      _saving == _Saving.nothing &&
      _error == null;

  @override
  void initState() {
    super.initState();
    final drafts = MunicipalReportDirectory.instance.verificationDrafts;
    final key =
        '${MunicipalSession.instance.profile.value.employeeId}:$referenceId';
    if (!drafts.containsKey(key) && drafts.length >= 100) {
      drafts.remove(drafts.keys.first);
    }
    _checked = drafts.putIfAbsent(key, () => _savedChecks);
  }

  void _toggle(int index) => setState(() {
    if (!_checked.add(index)) _checked.remove(index);
  });

  Future<void> _save({required bool thenAssign}) async {
    if (!_usable) return;
    if (thenAssign && !_dirty && report.verifiedAt != null) {
      widget.onAssignTeam?.call();
      return;
    }
    setState(
      () => _saving = thenAssign ? _Saving.andAssigning : _Saving.checklist,
    );
    try {
      final verified = await MunicipalReportDirectory.instance.saveVerification(
        referenceId,
        _checked,
      );
      if (!mounted) return;
      setState(() => _saving = _Saving.nothing);
      if (thenAssign && verified) widget.onAssignTeam?.call();
    } catch (error) {
      _fail(error);
    }
  }

  Future<void> _reject() async {
    final decision = await showRejectReportSheet(context, initial: _decision);
    if (!mounted || decision == null || !_usable) return;
    setState(() {
      _decision = decision;
      _saving = _Saving.rejection;
    });
    try {
      await MunicipalReportDirectory.instance.rejectOnServer(
        referenceId,
        decision.reason,
        decision.category,
      );
      if (!mounted) return;
      setState(() {
        _saving = _Saving.nothing;
        _state = MunicipalVerificationViewState.rejected;
      });
    } catch (error) {
      _fail(error);
    }
  }

  void _fail(Object error) {
    if (!mounted) return;
    setState(() {
      _saving = _Saving.nothing;
      _error = refusedMessage(error) ?? ReportNotSavedCard.unconfirmed;
    });
  }

  /// Reads the report again. The ticks go back to what the server has, so a
  /// check made on another device isn't undone.
  Future<void> _reload() async {
    try {
      await MunicipalReportDirectory.instance.refresh();
      if (!mounted) return;
      setState(() {
        _checked
          ..clear()
          ..addAll(_savedChecks);
        _error = null;
        _state =
            MunicipalReportDirectory.instance.byReferenceId(referenceId) == null
            ? MunicipalVerificationViewState.error
            : MunicipalVerificationViewState.loaded;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _state = MunicipalVerificationViewState.error);
      }
    }
  }

  String? get _savedLine {
    if (_dirty) return 'Not saved';
    final at = report.verificationSavedAt;
    if (at == null) return null;
    final by = report.verificationSavedBy;
    return 'Saved ${civicMomentWord(at)}${by == null ? '' : ' by $by'}';
  }

  Widget? get _view {
    switch (_state) {
      case MunicipalVerificationViewState.loading:
        return const GhanaLoadingIndicator();
      case MunicipalVerificationViewState.rejected:
        return ReportRejected(
          referenceId: referenceId,
          onLeave: widget.onBackToInbox,
        );
      case MunicipalVerificationViewState.error:
        return ReportStateView.failed(onRetry: _reload);
      case MunicipalVerificationViewState.permissionDenied:
        return ReportStateView.denied(onLeave: widget.onBackToInbox);
      default:
        if (live &&
            !(report.status == ReportStatus.underReview &&
                report.reviewedByCurrentUser)) {
          return ReportStateView(
            icon: AppIcons.permissionDenied,
            title: 'Start the review first',
            message: 'Only the officer reviewing this report can verify it.',
            actionLabel: 'Back to the report',
            onAction: widget.onBack,
          );
        }
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final submitted = report.createdAt;
    // Once the report was rejected the checklist is over, so Back skips it and
    // shows how the report closed.
    final checklistOver =
        _state == MunicipalVerificationViewState.rejected &&
        widget.onBackToReport != null;
    final page = ReportPage(
      title: 'Verify $referenceId',
      onBack: checklistOver ? widget.onBackToReport : widget.onBack,
      state: _view,
      main: [
        if (_state == MunicipalVerificationViewState.offline)
          const ReportOfflineNotice(),
        if (_state == MunicipalVerificationViewState.disabled)
          const PaneCard(
            icon: AppIcons.warning,
            title: 'No longer open for review',
            children: [],
          ),
        if (_error != null)
          ReportNotSavedCard(message: _error!, onReload: _reload),
        ReportHead(
          title: report.title,
          facts: [
            report.category.label,
            recordedText(report.locationLabel),
            if (submitted != null) 'Submitted ${civicMomentWord(submitted)}',
          ],
        ),
        PaneCard(
          icon: AppIcons.reportVerified,
          title: 'Checklist',
          info:
              'Tick what you have checked. Save it to carry on later. A team '
              'can be assigned once the four required checks are done.',
          infoItems: [
            for (final (label, meaning) in reportVerificationLabels)
              '$label: $meaning.',
          ],
          children: [
            Column(
              children: [
                for (final (index, check) in reportVerificationLabels.indexed)
                  _CheckRow(
                    label: check.$1,
                    required: index < requiredVerificationChecks,
                    checked: _checked.contains(index),
                    onTap: _usable ? () => _toggle(index) : null,
                  ),
              ],
            ),
          ],
        ),
        Semantics(
          liveRegion: true,
          child: Text(
            [
              '$_requiredDone of $requiredVerificationChecks required checks '
                  'done',
              ?_savedLine,
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (live)
              GideonNote(
                reportId: report.apiId!,
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
              ),
            CitizenCard(report),
          ],
        ),
      ],
      actions: [
        ReportAction(
          'Reject report',
          style: ReportActionStyle.destructive,
          busy: _saving == _Saving.rejection,
          busyLabel: 'Rejecting report',
          onPressed: _usable ? _reject : null,
        ),
        ReportAction(
          'Save checklist',
          style: ReportActionStyle.secondary,
          busy: _saving == _Saving.checklist,
          busyLabel: 'Saving checklist',
          onPressed: _usable && _dirty ? () => _save(thenAssign: false) : null,
        ),
        ReportAction(
          'Continue to assignment',
          busy: _saving == _Saving.andAssigning,
          busyLabel: 'Saving checklist',
          onPressed: _usable && _requiredDone == requiredVerificationChecks
              ? () => _save(thenAssign: true)
              : null,
        ),
      ],
    );
    return PopScope(
      canPop: !checklistOver,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) widget.onBackToReport?.call();
      },
      child: page,
    );
  }
}

enum _Saving { nothing, checklist, andAssigning, rejection }

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.label,
    required this.required,
    required this.checked,
    required this.onTap,
  });

  final String label;
  final bool required;
  final bool checked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.allSm,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppDimensions.controlHeightStandard,
          ),
          child: Row(
            children: [
              SizedBox.square(
                dimension: AppSpacing.lg,
                child: Checkbox(
                  value: checked,
                  onChanged: onTap == null ? null : (_) => onTap!(),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              const SizedBox(width: AppSpacing.sm + AppSpacing.xs),
              // Large text puts the two words under each other.
              Expanded(
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  children: [
                    Text(label, style: theme.textTheme.labelLarge),
                    Text(
                      required ? 'Required' : 'Optional',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
