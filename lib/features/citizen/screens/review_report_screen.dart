import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../models/region.dart';
import '../../../models/report_category.dart';
import '../../../services/api_client.dart';
import '../../../services/app_cache_service.dart';
import '../../../services/maintenance_status_service.dart';
import '../../../widgets/evidence_image_viewer.dart';
import '../models/civic_report.dart';
import '../services/location_service.dart';
import '../services/report_crud_service.dart';
import '../services/report_submission_store.dart';
import '../widgets/create_report_frame.dart';
import '../widgets/posting_rules_sheet.dart';
import '../widgets/report_category_row.dart';
import '../widgets/reports_paused_notice.dart';
import 'citizen_tab_routes.dart';
import 'report_submitted_screen.dart';
import '../../../widgets/app_message.dart';

typedef ReportSubmitter =
    Future<CivicReport> Function(
      ReportDraft draft, {
      double? submissionLatitude,
      double? submissionLongitude,
    });

/// Create Report step 4 (Figma 52:301), and on its own route the page that
/// recovers a submission whose answer never came back.
class ReviewReportScreen extends StatefulWidget {
  const ReviewReportScreen({
    super.key,
    this.reportTitle,
    this.reportDescription,
    this.reportCategory,
    this.categoryOrigin = CategoryOrigin.rules,
    this.reportLocationLabel,
    this.reportCommunity,
    this.reportLatitude,
    this.reportLongitude,
    this.reportRegion,
    this.reportAssembly,
    this.photos = const [],
    this.photoIsFromCamera = const [],
    this.locationService = const LocationService(),
    this.submitReport,
    this.recovering = false,
    this.onBack,
    this.onEdit,
    this.onCategory,
  });

  static const String routeName = '/citizen/review-report';

  final String? reportTitle;
  final String? reportDescription;
  final String? reportCategory;

  final CategoryOrigin categoryOrigin;
  final String? reportLocationLabel;
  final String? reportCommunity;
  final double? reportLatitude;
  final double? reportLongitude;
  final Region? reportRegion;
  final String? reportAssembly;
  final List<XFile> photos;
  final List<bool> photoIsFromCamera;
  final LocationService locationService;

  /// A screen-local seam for deterministic UI tests. Production continues to
  /// use [ReportCrudService.createReport].
  final ReportSubmitter? submitReport;
  final bool recovering;

  /// One step back inside Create Report. Null on a page of its own.
  final VoidCallback? onBack;
  final ValueChanged<ReportDraftStep>? onEdit;
  final ValueChanged<ReportCategory>? onCategory;

  factory ReviewReportScreen.recover(ReportDraft draft) => ReviewReportScreen(
    reportTitle: draft.title,
    reportDescription: draft.description,
    reportCategory: draft.category,
    categoryOrigin: draft.categoryOrigin,
    reportLocationLabel: draft.location,
    reportCommunity: draft.community,
    reportLatitude: draft.latitude,
    reportLongitude: draft.longitude,
    reportRegion: draft.region,
    reportAssembly: draft.assembly,
    photos: draft.photoPaths.map(XFile.new).toList(),
    photoIsFromCamera: draft.photoIsFromCamera,
    recovering: true,
  );

  @override
  State<ReviewReportScreen> createState() => _ReviewReportScreenState();
}

class _ReviewReportScreenState extends State<ReviewReportScreen> {
  Position? _submissionPosition;
  double? _pinDistanceMeters;
  bool _isSubmitting = false;
  late bool _pending;
  late final String? _owner;
  late final int _session;
  bool get _sameSession =>
      _owner == AppCacheService.instance.activeAccountId &&
      _session == AppCacheService.instance.sessionGeneration;

  @override
  void initState() {
    super.initState();
    _pending = widget.recovering;
    _owner = AppCacheService.instance.activeAccountId;
    _session = AppCacheService.instance.sessionGeneration;
    _captureSubmissionPosition();
  }

  Future<void> _captureSubmissionPosition() async {
    final result = await widget.locationService.requestCurrentPosition();
    if (!mounted || result.position == null) return;
    final position = result.position!;
    final latitude = widget.reportLatitude;
    final longitude = widget.reportLongitude;
    setState(() {
      _submissionPosition = position;
      _pinDistanceMeters = latitude != null && longitude != null
          ? Geolocator.distanceBetween(
              latitude,
              longitude,
              position.latitude,
              position.longitude,
            )
          : null;
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_sameSession) return;
    setState(() => _isSubmitting = true);

    try {
      final draft = ReportDraft(
        title: widget.reportTitle ?? '',
        description: widget.reportDescription ?? '',
        category: widget.reportCategory ?? '',
        categoryOrigin: widget.categoryOrigin,
        location: widget.reportLocationLabel ?? '',
        community: widget.reportCommunity ?? '',
        latitude: widget.reportLatitude,
        longitude: widget.reportLongitude,
        region: widget.reportRegion,
        assembly: widget.reportAssembly,
        photoPaths: [for (final photo in widget.photos) photo.path],
        photoIsFromCamera: [
          for (var index = 0; index < widget.photos.length; index++)
            index < widget.photoIsFromCamera.length
                ? widget.photoIsFromCamera[index]
                : false,
        ],
      );
      final report =
          await (widget.submitReport ??
              ReportCrudService.instance.createReport)(
            draft,
            submissionLatitude: _submissionPosition?.latitude,
            submissionLongitude: _submissionPosition?.longitude,
          );
      if (!mounted || !_sameSession) return;
      // Production clears its exact owner's draft before acknowledging the
      // durable receipt. Keep the injected test transport's success boundary.
      if (widget.submitReport != null) {
        await AppCacheService.instance.clearReportDraft(
          expectedAccount: _owner,
        );
      }
      if (!mounted || !_sameSession) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: ReportSubmittedScreen.routeName),
          builder: (_) => ReportSubmittedScreen(
            referenceNumber: report.referenceNumber,
            reportId: report.id,
            hasMunicipalCoverage: report.hasMunicipalCoverage,
            assembly: report.assembly,
          ),
        ),
        (route) => !_isAuthoringRoute(route),
      );
    } on ApiException catch (error) {
      await _checkPending();
      if (!mounted || !_sameSession) return;
      showAppMessage(context, error.message, tone: AppMessageTone.error);
    } catch (error) {
      await _checkPending();
      if (!mounted || !_sameSession) return;
      showAppMessage(
        context,
        error is FormatException
            ? error.message
            : 'Submission not confirmed. Check the same submission again.',
        tone: AppMessageTone.error,
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _checkPending() async {
    if (widget.submitReport != null || _owner == null) return;
    var pending = true;
    try {
      pending = await ReportSubmissionStore.instance.pending(_owner) != null;
    } catch (_) {
      // Invalid local recovery data must never silently become a new request.
    }
    if (mounted) setState(() => _pending = pending);
  }

  void _leaveRecovery() {
    if (_isSubmitting) return;
    Navigator.of(context).pushAndRemoveUntil(
      citizenReportsTabRoute(context),
      (route) => route.isFirst,
    );
  }

  bool _isAuthoringRoute(Route<dynamic> route) {
    final name = route.settings.name;
    return name == '/citizen/create-report' ||
        name == ReviewReportScreen.routeName;
  }

  void _back() {
    if (_isSubmitting) return;
    if (_pending) return _leaveRecovery();
    final onBack = widget.onBack;
    onBack == null ? Navigator.of(context).maybePop() : onBack();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: widget.onBack == null && !_isSubmitting && !_pending,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: ValueListenableBuilder<ReportIntakeStatus>(
      valueListenable: MaintenanceStatusService.instance.intake,
      builder: (context, intake, _) => _step(context, intake),
    ),
  );

  Widget _step(BuildContext context, ReportIntakeStatus intake) {
    final theme = Theme.of(context);
    final distance = _pinDistanceMeters ?? 0;
    final title = _clean(widget.reportTitle);
    final description = _clean(widget.reportDescription);
    final place = _clean(widget.reportLocationLabel);
    final category = _clean(widget.reportCategory);
    final assembly = _clean(widget.reportAssembly);
    final photos = widget.photos;
    final edit = _pending || _isSubmitting ? null : widget.onEdit;
    return CreateReportFrame(
      step: ReportDraftStep.review,
      heading: 'Check and send',
      line: _pending
          ? 'This report may already be saved. Check it again, or look in My Reports.'
          : 'Make sure everything looks right.',
      leaving: !_isSubmitting,
      onBack: _isSubmitting ? null : _back,
      secondary: _pending ? 'My Reports' : null,
      secondaryOutlined: true,
      onSecondary: _leaveRecovery,
      actionLabel: _pending ? 'Check submission again' : 'Send report',
      busy: _isSubmitting,
      busyLabel: 'Sending report',
      note: _pending ? null : const PostingRulesAgreement(),
      onAction: intake.reportsPaused ? null : _submit,
      children: [
        if (intake.reportsPaused) ...[
          ReportsPausedNotice(
            status: intake,
            onMyReports: _isSubmitting ? null : _leaveRecovery,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Material(
          color: theme.colorScheme.surface,
          borderRadius: AppRadius.allMd,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _ReviewRow(
                icon: AppIcons.camera,
                label: 'Photos',
                value: photos.length == 1
                    ? '1 photo'
                    : '${photos.length} photos',
                onOpen: photos.isEmpty
                    ? null
                    : () => EvidenceImageViewer.openGallery(context, [
                        for (final photo in photos) photo.path,
                      ]),
                step: ReportDraftStep.photos,
                onEdit: edit,
              ),
              _ReviewRow(
                icon: AppIcons.location,
                label: 'Place',
                value: place.isEmpty ? 'The pin you picked' : place,
                more: assembly.isEmpty ? '' : 'Assembly: $assembly',
                step: ReportDraftStep.place,
                onEdit: edit,
              ),
              _ReviewRow(
                icon: AppIcons.category,
                label: 'Category',
                value: category.isEmpty ? 'Other' : category,
                below: CategoryOriginLine(widget.categoryOrigin),
                step: ReportDraftStep.details,
                onEdit: edit,
                action: edit == null || widget.onCategory == null
                    ? null
                    : ChangeCategoryButton(
                        current: ReportCategory.values
                            .where((value) => value.label == category)
                            .firstOrNull,
                        onPick: widget.onCategory,
                      ),
              ),
              _ReviewRow(
                icon: AppIcons.task,
                label: 'Details',
                value: title.isEmpty ? 'Untitled report' : title,
                more: description,
                step: ReportDraftStep.details,
                onEdit: edit,
              ),
            ],
          ),
        ),
        if (distance > 300) ...[
          const SizedBox(height: AppSpacing.md),
          CreateReportNotice(
            icon: AppIcons.warning,
            message:
                'You are about ${(distance / 10).round() * 10} m from the pinned issue. '
                'That is fine if the pin is right.',
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Text(
          'We send it to the right authority and you can follow it in My Reports.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.step,
    required this.onEdit,
    this.more = '',
    this.onOpen,
    this.below,
    this.action,
  });

  final IconData icon;
  final String label;
  final String value;
  final String more;
  final ReportDraftStep step;
  final ValueChanged<ReportDraftStep>? onEdit;
  final VoidCallback? onOpen;

  /// A line of its own under the value.
  final Widget? below;

  /// Replaces Edit where the change happens in place.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final onEdit = this.onEdit;
    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.only(
          left: AppSpacing.md,
          right: AppSpacing.xs,
          top: AppSpacing.sm,
          bottom: AppSpacing.sm,
        ),
        child: Row(
          children: [
            Icon(icon, size: AppIconSize.md, color: muted),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                    Text(
                      value,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    if (more.isNotEmpty)
                      Text(
                        more,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                    ?below,
                  ],
                ),
              ),
            ),
            if (action != null)
              action!
            else if (onEdit != null)
              PressScale(
                child: TextButton(
                  onPressed: () => onEdit(step),
                  child: Text(
                    'Edit',
                    semanticsLabel: 'Edit ${label.toLowerCase()}',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _clean(String? value) => value?.trim() ?? '';
