import 'package:civic_voice/core/widgets/press_scale.dart';
import '../../../widgets/report_location_map_screen.dart';
import '../../../widgets/evidence_image_viewer.dart';
import 'package:civic_voice/core/theme/app_map_style.dart';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../widgets/busy_indicator.dart';

import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/region.dart';
import '../../../services/app_cache_service.dart';
import '../../../services/api_client.dart';
import '../models/civic_report.dart';
import '../widgets/civic_glass_card.dart';
import '../services/report_crud_service.dart';
import '../services/location_service.dart';
import '../widgets/civic_app_chrome.dart';
import 'report_submitted_screen.dart';
import 'citizen_tab_routes.dart';
import '../services/report_submission_store.dart';
import '../../../services/maintenance_status_service.dart';
import '../widgets/reports_paused_notice.dart';

typedef ReportSubmitter =
    Future<CivicReport> Function(
      ReportDraft draft, {
      double? submissionLatitude,
      double? submissionLongitude,
    });

class ReviewReportScreen extends StatefulWidget {
  const ReviewReportScreen({
    super.key,
    this.reportTitle,
    this.reportDescription,
    this.reportCategory,
    this.reportLocationLabel,
    this.reportCommunity,
    this.reportLatitude,
    this.reportLongitude,
    this.reportRegion,
    this.reportAssembly,
    this.photos = const [],
    this.photoIsFromCamera = const [],
    this.locationService = const LocationService(),
    this.returnToReports = false,
    this.submitReport,
    this.recovering = false,
  });

  static const String routeName = '/citizen/review-report';

  final String? reportTitle;
  final String? reportDescription;
  final String? reportCategory;
  final String? reportLocationLabel;
  final String? reportCommunity;
  final double? reportLatitude;
  final double? reportLongitude;
  final Region? reportRegion;
  final String? reportAssembly;
  final List<XFile> photos;
  final List<bool> photoIsFromCamera;
  final LocationService locationService;
  final bool returnToReports;

  /// A screen-local seam for deterministic UI tests. Production continues to
  /// use [ReportCrudService.createReport].
  final ReportSubmitter? submitReport;
  final bool recovering;

  factory ReviewReportScreen.recover(
    ReportDraft draft, {
    bool returnToReports = false,
  }) => ReviewReportScreen(
    reportTitle: draft.title,
    reportDescription: draft.description,
    reportCategory: draft.category,
    reportLocationLabel: draft.location,
    reportCommunity: draft.community,
    reportLatitude: draft.latitude,
    reportLongitude: draft.longitude,
    reportRegion: draft.region,
    reportAssembly: draft.assembly,
    photos: draft.photoPaths.map(XFile.new).toList(),
    photoIsFromCamera: draft.photoIsFromCamera,
    recovering: true,
    returnToReports: returnToReports,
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
            reportTitle: widget.reportTitle,
            reportCategory: widget.reportCategory,
            reportLocationLabel: widget.reportLocationLabel,
            photoCount: widget.photos.length,
            hasMunicipalCoverage: report.hasMunicipalCoverage,
            returnToReports: widget.returnToReports,
          ),
        ),
        (route) => !_isAuthoringRoute(route),
      );
    } on ApiException catch (error) {
      await _checkPending();
      if (!mounted || !_sameSession) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (error) {
      await _checkPending();
      if (!mounted || !_sameSession) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is FormatException
                ? error.message
                : 'Submission not confirmed. Check the same submission again.',
          ),
        ),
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
        name == '/citizen/photo-upload' ||
        name == ReviewReportScreen.routeName;
  }

  void _editPreviousStep() {
    if (_isSubmitting) return;
    if (_pending) return _leaveRecovery();
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 360;
    final horizontalPadding = compact ? AppSpacing.sm : AppSpacing.md;

    final chromeInset = civicContentPadding(context).copyWith(
      bottom:
          MediaQuery.paddingOf(context).bottom +
          MediaQuery.viewInsetsOf(context).bottom,
    );

    return PopScope(
      canPop: !_isSubmitting && !_pending,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _pending && !_isSubmitting) _leaveRecovery();
      },
      child: Scaffold(
        // See create_report_screen.dart's build() for why this is false and
        // paired with the keyboardVisible-guarded nav below.
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Positioned.fill(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  chromeInset.top + AppSpacing.xl,
                  horizontalPadding,
                  chromeInset.bottom + AppSpacing.xl,
                ),
                children: [
                  const _ReviewProgress(),
                  const SizedBox(height: AppSpacing.xl),
                  _ReportDetailsCard(
                    title: widget.reportTitle,
                    description: widget.reportDescription,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _CategoryCard(category: widget.reportCategory),
                  const SizedBox(height: AppSpacing.lg),
                  _LocationCard(
                    locationLabel: widget.reportLocationLabel,
                    community: widget.reportCommunity,
                    latitude: widget.reportLatitude,
                    longitude: widget.reportLongitude,
                  ),
                  if ((_pinDistanceMeters ?? 0) > 300) ...[
                    const SizedBox(height: AppSpacing.sm),
                    _LocationDiscrepancyBanner(
                      distanceMeters: _pinDistanceMeters!,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  _PhotosCard(photos: widget.photos),
                  const SizedBox(height: AppSpacing.lg),
                  ValueListenableBuilder<ReportIntakeStatus>(
                    valueListenable: MaintenanceStatusService.instance.intake,
                    builder: (context, intake, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (intake.reportsPaused) ...[
                          ReportsPausedNotice(
                            status: intake,
                            onMyReports: _isSubmitting ? null : _leaveRecovery,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                        _SubmitCard(
                          onSubmit: _submit,
                          onBack: _editPreviousStep,
                          submitting: _isSubmitting,
                          pending: _pending,
                          paused: intake.reportsPaused,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: CivicTopBar(
                title: 'Review Report',
                showNotifications: false,
                onBack: _editPreviousStep,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewProgress extends StatelessWidget {
  const _ReviewProgress();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Step 5 of 6',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: AppFontWeight.semiBold,
              ),
            ),
            const Spacer(),
            Text(
              '85% complete',
              style: theme.textTheme.labelMedium?.copyWith(
                color: AppSemanticColors.of(context).actionText,
                fontWeight: AppFontWeight.semiBold,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ClipRRect(
          borderRadius: AppRadius.allXl,
          child: LinearProgressIndicator(
            value: 0.85,
            minHeight: 8,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
          ),
        ),
      ],
    );
  }
}

class _ReportDetailsCard extends StatelessWidget {
  const _ReportDetailsCard({required this.title, required this.description});

  final String? title;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cleanTitle = _clean(title);
    final cleanDescription = _clean(description);

    return _ReviewCard(
      icon: AppIcons.reportVerified,
      title: 'Report Details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            cleanTitle.isEmpty ? 'Untitled report' : cleanTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: AppFontWeight.bold,
            ),
          ),
          if (cleanDescription.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(cleanDescription, style: theme.textTheme.bodyMedium),
          ],
        ],
      ),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category});

  final String? category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cleanCategory = _clean(category);

    return _ReviewCard(
      icon: AppIcons.report,
      title: 'Category (Auto-detected)',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.1),
          borderRadius: AppRadius.allLg,
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
        ),
        child: Text(
          cleanCategory.isEmpty ? 'Not detected' : cleanCategory,
          style: theme.textTheme.labelLarge?.copyWith(
            color: AppSemanticColors.of(context).actionText,
            fontWeight: AppFontWeight.bold,
          ),
        ),
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.locationLabel,
    required this.community,
    required this.latitude,
    required this.longitude,
  });

  final String? locationLabel;
  final String? community;
  final double? latitude;
  final double? longitude;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cleanLocation = _clean(locationLabel);
    final cleanCommunity = _clean(community);
    final hasCoordinates = latitude != null && longitude != null;
    final target = hasCoordinates ? LatLng(latitude!, longitude!) : null;

    return _ReviewCard(
      icon: AppIcons.location,
      title: 'Location',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 220,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              borderRadius: AppRadius.allLg,
            ),
            child: target == null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          AppIcons.pinned,
                          color: AppSemanticColors.of(context).actionText,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Map preview appears after GPS capture',
                          style: theme.textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                : GoogleMap(
                    style: AppMapStyle.of(context),
                    initialCameraPosition: CameraPosition(
                      target: target,
                      zoom: 16,
                    ),
                    markers: {
                      Marker(
                        markerId: const MarkerId('review-location'),
                        position: target,
                      ),
                    },
                    liteModeEnabled: true,
                    zoomControlsEnabled: false,
                    myLocationButtonEnabled: false,
                    compassEnabled: false,
                    mapToolbarEnabled: false,
                    scrollGesturesEnabled: false,
                    zoomGesturesEnabled: false,
                    tiltGesturesEnabled: false,
                    rotateGesturesEnabled: false,
                  ),
          ),
          const SizedBox(height: AppSpacing.md),
          _InfoLine(
            icon: AppIcons.pinned,
            text: cleanLocation.isEmpty
                ? 'Current GPS location selected'
                : cleanLocation,
          ),
          ReportLocationPreviewAction(
            latitude: latitude,
            longitude: longitude,
            label: cleanLocation,
          ),
          if (cleanCommunity.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            _InfoLine(icon: AppIcons.navigate, text: cleanCommunity),
          ],
          if (hasCoordinates) ...[
            const SizedBox(height: AppSpacing.sm),
            _InfoLine(
              icon: AppIcons.myLocation,
              text:
                  '${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}',
            ),
          ],
        ],
      ),
    );
  }
}

class _PhotosCard extends StatelessWidget {
  const _PhotosCard({required this.photos});

  final List<XFile> photos;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return _ReviewCard(
      icon: AppIcons.camera,
      title: 'Photos',
      trailingText: '${photos.length}',
      child: photos.isEmpty
          ? const _InfoLine(
              icon: AppIcons.imageUnavailable,
              text: 'No photos attached.',
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 340 ? 2 : 3;
                final gap = AppSpacing.sm * (columns - 1);
                final itemWidth = (constraints.maxWidth - gap) / columns;

                return Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (var index = 0; index < photos.length; index++)
                      SizedBox(
                        width: itemWidth,
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: ClipRRect(
                            borderRadius: AppRadius.allLg,
                            child: InkWell(
                              key: ValueKey('review-draft-photo-$index'),
                              onTap: () => EvidenceImageViewer.openGallery(
                                context,
                                photos.map((photo) => photo.path).toList(),
                                initialIndex: index,
                              ),
                              child: Image.file(
                                File(photos[index].path),
                                semanticLabel: 'Preview attached photo',
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    ColoredBox(
                                      color:
                                          theme.colorScheme.surfaceContainerLow,
                                      child: const Center(
                                        child: Icon(AppIcons.imageUnavailable),
                                      ),
                                    ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

class _LocationDiscrepancyBanner extends StatelessWidget {
  const _LocationDiscrepancyBanner({required this.distanceMeters});

  final double distanceMeters;

  @override
  Widget build(BuildContext context) {
    final roundedDistance = (distanceMeters / 10).round() * 10;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.1),
        borderRadius: AppRadius.allLg,
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(AppIcons.info, color: AppColors.warning),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Your current location is ~${roundedDistance}m from the pinned '
              'issue. That\'s okay if you\'re reporting something nearby — '
              'just confirm the pin is accurate.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _SubmitCard extends StatelessWidget {
  const _SubmitCard({
    required this.onSubmit,
    required this.onBack,
    required this.submitting,
    required this.pending,
    this.paused = false,
  });

  final VoidCallback onSubmit;
  final VoidCallback onBack;
  final bool submitting;
  final bool pending;

  /// New reports are paused: Submit waits until they open again. The
  /// paused notice links to My Reports for a submission that may be saved.
  final bool paused;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CivicGlassCard(
      borderRadius: AppRadius.allXl,
      backgroundColor: AppColors.primary.withValues(alpha: 0.08),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            pending
                ? 'Check your submission'
                : paused
                ? 'Submit when reports open'
                : 'Ready to submit',
            style: theme.textTheme.titleMedium?.copyWith(
              color: AppSemanticColors.of(context).actionText,
              fontWeight: AppFontWeight.bold,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            pending
                ? 'This report may already be saved. Check it again using the same details and photos. You can also check My Reports.'
                : paused
                ? 'Your report is ready. You can send it once new reports open again.'
                : 'Your report will be sent to the civic team for review.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          PressScale(
            child: OutlinedButton(
              onPressed: submitting ? null : onBack,
              child: Text(pending ? 'My Reports' : 'Back to Photos'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          PressScale(
            child: FilledButton(
              onPressed: submitting || paused ? null : onSubmit,
              child: BusyLabel(
                busy: submitting,
                busyLabel: 'Submitting report',
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(AppIcons.statusSubmitted),
                    const SizedBox(width: AppSpacing.sm),
                    Text(pending ? 'Check submission again' : 'Submit Report'),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.icon,
    required this.title,
    required this.child,
    this.trailingText,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CivicGlassCard(
      borderRadius: AppRadius.allXl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _IconTile(icon: icon),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: AppFontWeight.bold,
                  ),
                ),
              ),
              if (trailingText != null) _CountBadge(label: trailingText!),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          child,
        ],
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: AppRadius.allLg,
      ),
      child: Icon(icon, color: AppSemanticColors.of(context).actionText),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: AppRadius.allXl,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: AppSemanticColors.of(context).actionText,
          fontWeight: AppFontWeight.bold,
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          color: AppSemanticColors.of(context).actionText,
          size: AppIconSize.md,
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
      ],
    );
  }
}

String _clean(String? value) => value?.trim() ?? '';
