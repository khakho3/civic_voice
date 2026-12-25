import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/widgets/steady_keyboard.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../services/api_client.dart';
import '../../../services/live_reads.dart';
import '../../../services/public_case_share.dart';
import '../../../services/screen_hold.dart';
import '../../../utils/report_steps.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/busy_indicator.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/journey_history.dart';
import '../../../widgets/pending_coverage_notice.dart';
import '../../../widgets/report_detail.dart';
import '../../../widgets/report_rows.dart';
import '../../../widgets/share_case.dart';
import '../../../widgets/status_badge.dart';
import '../models/civic_report.dart';
import '../services/report_crud_service.dart';
import '../widgets/civic_app_chrome.dart';
import 'citizen_tab_routes.dart';
import '../../../widgets/service_problem_view.dart';

/// One report as the person who sent it sees it (Figma 49:223).
class ReportTrackingScreen extends StatefulWidget {
  const ReportTrackingScreen({super.key, required this.reportId});

  static const String routeName = '/citizen/report-tracking';

  final String reportId;

  @override
  State<ReportTrackingScreen> createState() => _ReportTrackingScreenState();
}

class _ReportTrackingScreenState extends State<ReportTrackingScreen>
    with LiveScreen {
  /// The list brings most changes. This one is for a report that isn't in it.
  @override
  LiveRead get liveRead => LiveRead(
    topics: const {'reports'},
    concerns: (changes) => switch (changes['reports']) {
      final List<Object?> ids => ids.contains(widget.reportId),
      _ => true,
    },
    busy: () => _loading,
    read: () async {
      if (_listed() != null) return;
      final report = await _service.getReport(widget.reportId);
      if (mounted) setState(() => _report = report);
    },
  );

  final _service = ReportCrudService.instance;
  late CivicReport? _report = _listed();
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _service.reports.addListener(_listChanged);
    unawaited(_load());
  }

  @override
  void dispose() {
    _service.reports.removeListener(_listChanged);
    super.dispose();
  }

  CivicReport? _listed() {
    for (final report in _service.reports.value) {
      if (report.id == widget.reportId) return report;
    }
    return null;
  }

  void _listChanged() {
    final listed = _listed();
    if (listed != null && mounted) setState(() => _report = listed);
  }

  /// Reads the report itself, which may be missing from the list. What is
  /// already on screen stays when this fails.
  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _failed = false;
      });
    }
    try {
      final report = await _service.getReport(widget.reportId);
      if (mounted) setState(() => _report = report);
    } catch (_) {
      _failed = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openDashboard(BuildContext context) {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _openReports(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      citizenReportsTabRoute(context),
      (route) => route.isFirst,
    );
  }

  /// Opens Create on top of this screen, so its Back returns here.
  void _openCreateReport(BuildContext context) {
    Navigator.of(context).push(citizenCreateReportTabRoute(context));
  }

  void _openAlerts(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      citizenAlertsTabRoute(context),
      (route) => route.isFirst,
    );
  }

  void _openProfile(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      citizenProfileTabRoute(context),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final edge = MediaQuery.sizeOf(context).width < 360
        ? AppSpacing.sm
        : AppSpacing.md;
    final keyboardVisible = SteadyKeyboard.isOpen(context);
    final chrome = civicContentPadding(context);
    final report = _report;

    final nav = CivicBottomNav(
      selectedIndex: 1,
      onDestinationSelected: (index) {
        if (index == 0) {
          _openDashboard(context);
        } else if (index == 1) {
          _openReports(context);
        } else if (index == 2) {
          _openCreateReport(context);
        } else if (index == 3) {
          _openAlerts(context);
        } else if (index == 4) {
          _openProfile(context);
        }
      },
    );
    return Scaffold(
      // See create_report_screen.dart's build() for why this is false and
      // paired with the keyboardVisible-guarded nav below.
      resizeToAvoidBottomInset: false,
      body: CivicNavFrame(
        nav: nav,
        child: Stack(
          children: [
            CivicPageBody(
              child: report != null
                  ? ReportTrackingDetails(
                      report: report,
                      onPage: true,
                      onDeleted: () => _openReports(context),
                      padding: EdgeInsets.fromLTRB(
                        edge,
                        chrome.top + AppSpacing.md,
                        edge,
                        chrome.bottom + AppSpacing.xl,
                      ),
                    )
                  : Padding(
                      padding: chrome,
                      child: Center(
                        child: _loading
                            ? const GhanaLoadingIndicator()
                            : _failed
                            ? LoadFailedMessage(
                                title: "Couldn't load the report",
                                message: 'Check your connection and try again.',
                                onRetry: _load,
                              )
                            : AppStateMessage(
                                icon: AppIcons.empty,
                                title: 'Report not found',
                                primaryActionLabel: 'Back to my reports',
                                onPrimaryAction: () => _openReports(context),
                              ),
                      ),
                    ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: CivicTopBar(
                title: report == null
                    ? 'Report'
                    : 'Report ${report.referenceNumber}',
                showNotifications: false,
                onShare: report != null && report.canShare
                    ? () => _shareReport(context, report)
                    : null,
                onBack: () => Navigator.of(context).maybePop(),
              ),
            ),
            if (!keyboardVisible)
              Align(alignment: Alignment.bottomCenter, child: nav),
          ],
        ),
      ),
    );
  }
}

/// The cards for one report. The report's own page uses it full width, and My
/// Reports and Notifications show it beside their list on wide screens.
class ReportTrackingDetails extends StatefulWidget {
  const ReportTrackingDetails({
    super.key,
    required this.report,
    this.padding = EdgeInsets.zero,
    this.onDeleted,
    this.onPage = false,
  });

  final CivicReport report;

  /// Called after the citizen deletes the report. Beside a list the list
  /// itself drops the report, so nothing more is needed there.
  final VoidCallback? onDeleted;
  final EdgeInsets padding;

  /// On its own page the bar already names the report.
  final bool onPage;

  @override
  State<ReportTrackingDetails> createState() => _ReportTrackingDetailsState();
}

class _ReportTrackingDetailsState extends State<ReportTrackingDetails> {
  CombinedOriginal? _original;

  @override
  void initState() {
    super.initState();
    unawaited(_loadOriginal());
  }

  @override
  void didUpdateWidget(ReportTrackingDetails old) {
    super.didUpdateWidget(old);
    if (old.report.id != widget.report.id) _original = null;
    if (old.report.id != widget.report.id ||
        old.report.duplicateOfId != widget.report.duplicateOfId) {
      unawaited(_loadOriginal());
    }
  }

  /// A list row says that a report was combined, not what into.
  Future<void> _loadOriginal() async {
    final report = widget.report;
    if (report.duplicateOfId == null || report.combinedInto != null) return;
    try {
      final full = await ReportCrudService.instance.getReport(report.id);
      if (mounted && widget.report.id == report.id) {
        setState(() => _original = full?.combinedInto);
      }
    } catch (_) {
      // The status already says "Combined".
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = widget.report;
    final status = report.status;
    final original = report.combinedInto ?? _original;
    final submitted = status == ReportStatus.submitted;
    final inProgress = status == ReportStatus.inProgress;
    final pending = status == ReportStatus.pendingApproval;
    final sentBack = report.sendBackReason?.trim() ?? '';
    final rejection = report.rejectionReason?.trim() ?? '';
    // Work that was sent back leaves its old notes and photos on the report,
    // so they show only while they stand.
    final stands = pending || status == ReportStatus.resolved;
    final notes = stands ? report.resolutionNotes?.trim() ?? '' : '';
    final photos = stands
        ? splitCompletionPhotos(
            report.resolutionPhotoUrls,
            report.sendBackCount,
            report.lastCompletionPhotoCount,
          ).current
        : const <String>[];
    return ListView(
      padding: widget.padding,
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: ReportDetail(
            main: [
              ReportHead(
                title: report.title,
                place: report.location,
                statusLabel: report.statusLabel,
                // Combined is closed as a duplicate, not turned down.
                statusColor: report.isCombined
                    ? Theme.of(context).colorScheme.onSurfaceVariant
                    : status.color,
                description: report.description,
                // On its own page the bar has it.
                action: report.canShare && !widget.onPage
                    ? IconButton(
                        key: const ValueKey('citizen-share-top'),
                        tooltip: 'Share report',
                        onPressed: () => _shareReport(context, report),
                        icon: const Icon(AppIcons.share),
                      )
                    : null,
                facts: [
                  if (!widget.onPage) report.referenceNumber,
                  report.category,
                  report.community,
                  report.assembly ?? '',
                ],
              ),
              if (submitted && report.hasMunicipalCoverage != true)
                PendingCoverageNotice(assembly: report.assembly),
              if (inProgress &&
                  (sentBack.isNotEmpty || report.sendBackCount > 0))
                PaneCard(
                  key: const ValueKey('citizen-sent-back-notice'),
                  icon: AppIcons.statusSentBack,
                  title: 'Sent back to the team',
                  children: [
                    PaneLead(
                      sentBack.isEmpty
                          ? 'The officer asked the team to do more.'
                          : sentBack,
                    ),
                  ],
                ),
              if (rejection.isNotEmpty && !report.isCombined)
                PaneCard(
                  icon: AppIcons.statusRejected,
                  title: 'Why it was rejected',
                  children: [PaneLead(rejection)],
                ),
              if (original != null) _CombinedCard(original),
              if (notes.isNotEmpty || photos.isNotEmpty)
                FinishedWorkCard(
                  title: pending ? 'Finished work' : 'Resolution',
                  notes: notes,
                  photos: photos,
                  before: report.photoPaths.firstOrNull,
                ),
              ReportJourney(
                steps: reportSteps(
                  status: status,
                  times: {
                    ReportStatus.submitted: report.submittedAt,
                    ReportStatus.underReview: report.reviewedAt,
                    ReportStatus.assigned: report.assignedAt,
                    ReportStatus.inProgress: report.startedAt,
                    ReportStatus.pendingApproval: report.completionSubmittedAt,
                    ReportStatus.resolved: report.approvedAt,
                    ReportStatus.rejected: report.rejectedAt,
                  },
                  note: inProgress
                      ? report.progressNotes
                      : pending
                      ? 'An officer checks the work before this report closes.'
                      : null,
                  rejectedLabel: report.statusLabel,
                ),
                percent: inProgress || pending ? report.progressPercent : null,
                updatedAt: report.updatedAt,
                historyId: report.id,
                reloadKey: status,
              ),
              if (submitted)
                _ChangeReportCard(
                  key: ValueKey(
                    '${report.id}:${report.title}:${report.description}',
                  ),
                  report: report,
                  onDeleted: widget.onDeleted ?? () {},
                ),
              if (report.canShare) _ShareReportCard(report),
            ],
            side: [
              ReportPhotosCard(report.photoPaths),
              ReportPlaceCard(
                place: report.location,
                latitude: report.latitude,
                longitude: report.longitude,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> _shareReport(BuildContext context, CivicReport report) =>
    shareCase(
      context,
      PublicCaseSummary(
        reference: report.referenceNumber,
        title: report.title,
        status: report.status.name,
        locality: report.community,
        assembly: report.assembly,
      ),
    );

/// Takes the place of "Change this report" once an officer has started the
/// review. The public page doesn't exist before that.
class _ShareReportCard extends StatelessWidget {
  const _ShareReportCard(this.report);

  final CivicReport report;

  @override
  Widget build(BuildContext context) => PaneCard(
    key: const ValueKey('citizen-share-report'),
    icon: AppIcons.share,
    title: 'Share this report',
    info:
        'Anyone with the link sees the title, first photo, area and progress. '
        'Your name, number, description and exact address are never shown.',
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: PressScale(
          child: OutlinedButton.icon(
            onPressed: () => _shareReport(context, report),
            icon: const Icon(AppIcons.share),
            label: const Text('Share'),
          ),
        ),
      ),
    ],
  );
}

/// The original a combined report now follows: its reference, status and
/// progress, with nothing about who filed it.
class _CombinedCard extends StatelessWidget {
  const _CombinedCard(this.original);

  final CombinedOriginal original;

  @override
  Widget build(BuildContext context) => PaneCard(
    key: const ValueKey('citizen-combined-notice'),
    icon: AppIcons.report,
    title: 'Combined with ${original.referenceNumber}',
    trailing: ReportStatusPill(
      label: original.status.label,
      color: original.status.color,
      maxLines: 2,
    ),
    children: [
      const PaneLead(
        'An officer found it is the same issue. You get its updates from now '
        'on.',
      ),
      if (original.progressPercent != null)
        ReportPercent(
          original.progressPercent!,
          label: '${original.referenceNumber} work progress',
        ),
      ReportHistoryCard(
        key: ValueKey('combined-history-${original.id}'),
        reportId: original.id,
        reloadKey: original.status,
        loader: (_) async => JourneyStep.listFrom(original.history),
      ),
    ],
  );
}

/// Lets the citizen change or remove a report while nobody has started
/// reviewing it. The server owns the rule and answers 409 once review starts.
class _ChangeReportCard extends StatefulWidget {
  const _ChangeReportCard({
    super.key,
    required this.report,
    required this.onDeleted,
  });

  final CivicReport report;
  final VoidCallback onDeleted;

  @override
  State<_ChangeReportCard> createState() => _ChangeReportCardState();
}

class _ChangeReportCardState extends State<_ChangeReportCard> {
  /// The card goes away once an officer starts the review. Not while its text
  /// is being changed: saving then says so.
  late final _release = ScreenHold.instance.holdWhile(
    () => _editing && _changed,
  );

  @override
  void initState() {
    super.initState();
    _release;
  }

  late final TextEditingController _title = TextEditingController(
    text: widget.report.title,
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.report.description,
  );
  bool _editing = false;
  bool _busy = false;
  String? _error;

  bool get _changed =>
      _title.text.trim() != widget.report.title.trim() ||
      _description.text.trim() != widget.report.description.trim();

  String? get _titleError {
    final length = _title.text.trim().length;
    return length < 3 || length > 120
        ? 'Use 3 to 120 characters for the title.'
        : null;
  }

  @override
  void dispose() {
    _release();
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<bool> _send(Future<void> Function() change) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await change();
    } catch (failure) {
      error = failure is ApiException && failure.statusCode == 409
          ? 'An officer has started reviewing this report, so it can no longer '
                'be changed.'
          : 'The change could not be saved. Try again.';
    }
    if (!mounted) return false;
    setState(() {
      _busy = false;
      _error = error;
    });
    return error == null;
  }

  Future<void> _save() async {
    final saved = await _send(
      () => ReportCrudService.instance.updateReport(
        widget.report.id,
        widget.report.copyWith(
          title: _title.text.trim(),
          description: _description.text.trim(),
        ),
      ),
    );
    if (saved && mounted) setState(() => _editing = false);
  }

  Future<void> _delete() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this report?',
      message: "It will be removed with its photos and can't be restored.",
      confirmLabel: 'Delete report',
      destructive: true,
      icon: AppIcons.delete,
    );
    if (!confirmed || !mounted) return;
    if (await _send(
      () => ReportCrudService.instance.deleteReport(widget.report.id),
    )) {
      widget.onDeleted();
    }
  }

  void _cancel() => setState(() {
    _title.text = widget.report.title;
    _description.text = widget.report.description;
    _editing = false;
    _error = null;
  });

  void _typed(String _) => setState(() => _error = null);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final errorText = AppSemanticColors.of(context).errorText;
    return PaneCard(
      icon: AppIcons.edit,
      title: 'Change this report',
      info: 'You can edit or delete it until an officer starts reviewing it.',
      children: [
        if (_editing) ...[
          TextField(
            key: const ValueKey('citizen-edit-title'),
            controller: _title,
            enabled: !_busy,
            onChanged: _typed,
            maxLength: 120,
            decoration: InputDecoration(
              labelText: 'Title',
              errorText: _titleError,
            ),
          ),
          TextField(
            key: const ValueKey('citizen-edit-description'),
            controller: _description,
            enabled: !_busy,
            onChanged: _typed,
            maxLength: 2000,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
        ],
        if (_error != null)
          Semantics(
            liveRegion: true,
            child: Text(
              _error!,
              style: theme.textTheme.bodyMedium?.copyWith(color: errorText),
            ),
          ),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: _editing
              ? [
                  PressScale(
                    child: TextButton(
                      onPressed: _busy ? null : _cancel,
                      child: const Text('Cancel'),
                    ),
                  ),
                  PressScale(
                    child: FilledButton(
                      onPressed: _busy || !_changed || _titleError != null
                          ? null
                          : _save,
                      child: BusyLabel(
                        busy: _busy,
                        busyLabel: 'Saving',
                        child: const Text('Save changes'),
                      ),
                    ),
                  ),
                ]
              : [
                  PressScale(
                    child: TextButton(
                      onPressed: _busy ? null : _delete,
                      style: TextButton.styleFrom(foregroundColor: errorText),
                      child: const Text('Delete report'),
                    ),
                  ),
                  PressScale(
                    child: OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _editing = true),
                      child: const Text('Edit report'),
                    ),
                  ),
                ],
        ),
      ],
    );
  }
}
