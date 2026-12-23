import 'package:civic_voice/core/widgets/press_scale.dart';
import '../../../widgets/evidence_image_viewer.dart';
import 'dart:io';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/region.dart';
import '../../../services/app_cache_service.dart';
import '../../../services/maintenance_status_service.dart';
import '../services/gallery_photo_location.dart';
import '../widgets/civic_glass_card.dart';
import '../models/report_draft.dart';
import '../models/photo_upload_view_state.dart';
import '../widgets/civic_app_chrome.dart';
import 'review_report_screen.dart';
import '../../../widgets/app_message.dart';

class PhotoUploadScreen extends StatefulWidget {
  const PhotoUploadScreen({
    super.key,
    this.initialState = PhotoUploadViewState.uploadComplete,
    this.initialPhotos = const [],
    this.initialPhotoIsFromCamera = const [],
    this.reportTitle,
    this.reportDescription,
    this.reportCategory,
    this.reportLocationLabel,
    this.reportCommunity,
    this.reportLatitude,
    this.reportLongitude,
    this.reportRegion,
    this.reportAssembly,
    this.returnToReports = false,
    this.resumeReview = false,
  });

  static const String routeName = '/citizen/photo-upload';

  final PhotoUploadViewState initialState;
  final List<XFile> initialPhotos;
  final List<bool> initialPhotoIsFromCamera;
  final String? reportTitle;
  final String? reportDescription;
  final String? reportCategory;
  final String? reportLocationLabel;
  final String? reportCommunity;
  final double? reportLatitude;
  final double? reportLongitude;
  final Region? reportRegion;
  final String? reportAssembly;
  final bool returnToReports;
  final bool resumeReview;

  @override
  State<PhotoUploadScreen> createState() => _PhotoUploadScreenState();
}

class _PhotoUploadScreenState extends State<PhotoUploadScreen> {
  // Photos per report and size per photo, as a Super Admin set them. The
  // API's fixed limits until the status check answers.
  EvidenceLimits get _limits =>
      MaintenanceStatusService.instance.evidenceLimits.value;
  int get _maxPhotos => _limits.maxReportPhotos;
  int get _minPhotos => _limits.minReportPhotos;

  final ImagePicker _picker = ImagePicker();
  late PhotoUploadViewState _state;
  late final List<XFile> _photos;
  late final List<bool> _photoIsFromCamera;

  bool get _hasMinimumPhotos => _photos.length >= _minPhotos;
  bool get _isBlocked => _state == PhotoUploadViewState.offline;

  @override
  void initState() {
    super.initState();
    final cachedPaths = AppCacheService.instance.reportDraft?.photoPaths;
    final cachedSources =
        AppCacheService.instance.reportDraft?.photoIsFromCamera;
    _photos = widget.initialPhotos.isNotEmpty
        ? List<XFile>.of(widget.initialPhotos)
        : [for (final path in cachedPaths ?? const <String>[]) XFile(path)];
    final sourceValues = widget.initialPhotos.isNotEmpty
        ? widget.initialPhotoIsFromCamera
        : cachedSources ?? const <bool>[];
    _photoIsFromCamera = [
      for (var index = 0; index < _photos.length; index++)
        index < sourceValues.length ? sourceValues[index] : false,
    ];
    _state = _photos.isEmpty ? PhotoUploadViewState.empty : widget.initialState;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.resumeReview && _hasMinimumPhotos) {
        _openReview();
      } else {
        unawaited(_recoverLostData());
      }
    });
  }

  Future<void> _recoverLostData() async {
    try {
      final response = await _picker.retrieveLostData();
      if (!mounted || response.isEmpty) return;

      if (response.exception != null) {
        setState(() => _state = PhotoUploadViewState.uploadFailed);
        return;
      }

      final recovered =
          response.files ?? [if (response.file != null) response.file!];
      if (recovered.isEmpty) return;

      final remaining = _maxPhotos - _photos.length;
      if (remaining <= 0) return;

      setState(() {
        final recoveredPhotos = recovered.take(remaining).toList();
        _photos.addAll(recoveredPhotos);
        _photoIsFromCamera.addAll(
          List<bool>.filled(recoveredPhotos.length, false),
        );
        _state = PhotoUploadViewState.uploadComplete;
      });
      unawaited(_persistPhotos());
    } catch (_) {
      if (!mounted) return;
      setState(() => _state = PhotoUploadViewState.uploadFailed);
    }
  }

  Future<void> _takePhoto() async {
    if (_photos.length >= _maxPhotos) return;
    setState(() => _state = PhotoUploadViewState.cameraPermission);

    try {
      final photo = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 82,
        maxWidth: 1600,
      );
      if (!mounted) return;
      final kept = photo == null ? const <XFile>[] : await _withinSize([photo]);
      if (!mounted) return;
      if (kept.isEmpty) {
        setState(
          () => _state = _photos.isEmpty
              ? PhotoUploadViewState.empty
              : PhotoUploadViewState.uploadComplete,
        );
        return;
      }
      setState(() {
        _photos.add(kept.single);
        _photoIsFromCamera.add(true);
        _state = PhotoUploadViewState.uploadComplete;
      });
      await _persistPhotos();
    } on PlatformException {
      if (!mounted) return;
      setState(() => _state = PhotoUploadViewState.cameraDenied);
    } catch (_) {
      if (!mounted) return;
      setState(() => _state = PhotoUploadViewState.uploadFailed);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_photos.length >= _maxPhotos) return;

    try {
      await GalleryPhotoLocation.prepare();
      if (!mounted) return;
      final remaining = _maxPhotos - _photos.length;
      final selected = await _picker.pickMultiImage(
        imageQuality: 82,
        maxWidth: 1600,
        limit: remaining,
      );
      if (!mounted) return;
      final kept = await _withinSize(selected);
      if (!mounted) return;
      if (kept.isEmpty) {
        setState(
          () => _state = _photos.isEmpty
              ? PhotoUploadViewState.empty
              : PhotoUploadViewState.uploadComplete,
        );
        return;
      }
      setState(() {
        final selectedPhotos = kept.take(remaining).toList();
        _photos.addAll(selectedPhotos);
        _photoIsFromCamera.addAll(
          List<bool>.filled(selectedPhotos.length, false),
        );
        _state = PhotoUploadViewState.uploadComplete;
      });
      await _persistPhotos();
    } on PlatformException {
      if (!mounted) return;
      setState(() => _state = PhotoUploadViewState.galleryDenied);
    } catch (_) {
      if (!mounted) return;
      setState(() => _state = PhotoUploadViewState.uploadFailed);
    }
  }

  /// Leaves out photos over the size limit and says so. The API refuses
  /// them anyway; this saves the citizen a failed upload.
  Future<List<XFile>> _withinSize(List<XFile> photos) async {
    final maxBytes = _limits.maxPhotoBytes;
    final kept = <XFile>[];
    for (final photo in photos) {
      final size = await photo.length();
      if (size <= maxBytes) kept.add(photo);
    }
    if (kept.length < photos.length && mounted) {
      showAppMessage(
        context,
        'Each photo must be at most ${_limits.maxPhotoSizeMb} MB. '
        'Larger photos were left out.',
        tone: AppMessageTone.warning,
      );
    }
    return kept;
  }

  void _removePhoto(XFile photo) {
    setState(() {
      final index = _photos.indexOf(photo);
      if (index < 0) return;
      _photos.removeAt(index);
      _photoIsFromCamera.removeAt(index);
      _state = _photos.isEmpty
          ? PhotoUploadViewState.empty
          : PhotoUploadViewState.uploadComplete;
    });
    unawaited(_persistPhotos());
  }

  Future<void> _persistPhotos() async {
    final cached = AppCacheService.instance.reportDraft;
    final draft =
        cached ??
        ReportDraft(
          title: widget.reportTitle ?? '',
          description: widget.reportDescription ?? '',
          category: widget.reportCategory ?? '',
          location: widget.reportLocationLabel ?? '',
          community: widget.reportCommunity ?? '',
          latitude: widget.reportLatitude,
          longitude: widget.reportLongitude,
          region: widget.reportRegion,
          assembly: widget.reportAssembly,
        );
    await AppCacheService.instance.saveReportPhotos(
      draft.copyWith(photoIsFromCamera: List<bool>.of(_photoIsFromCamera)),
      [for (final photo in _photos) photo.path],
    );
  }

  void _openReview() {
    if (_isBlocked || !_hasMinimumPhotos) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: ReviewReportScreen.routeName),
        builder: (_) => ReviewReportScreen(
          reportTitle: widget.reportTitle,
          reportDescription: widget.reportDescription,
          reportCategory: widget.reportCategory,
          reportLocationLabel: widget.reportLocationLabel,
          reportCommunity: widget.reportCommunity,
          reportLatitude: widget.reportLatitude,
          reportLongitude: widget.reportLongitude,
          reportRegion: widget.reportRegion,
          reportAssembly: widget.reportAssembly,
          photos: List<XFile>.of(_photos),
          photoIsFromCamera: List<bool>.of(_photoIsFromCamera),
          returnToReports: widget.returnToReports,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // See create_report_screen.dart's build() for why this is false and
      // paired with the keyboardVisible-guarded nav below.
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 360;
                final horizontalPadding = compact
                    ? AppSpacing.sm
                    : AppSpacing.md;
                final chromeInset = civicContentPadding(context).copyWith(
                  bottom:
                      MediaQuery.paddingOf(context).bottom +
                      MediaQuery.viewInsetsOf(context).bottom,
                );

                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    chromeInset.top + AppSpacing.lg,
                    horizontalPadding,
                    chromeInset.bottom + AppSpacing.lg,
                  ),
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _StepProgress(),
                        const SizedBox(height: AppSpacing.xl),
                        Text(
                          'Add Photos',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Attach clear photos so the municipal team can understand the issue before assigning it.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _PhotoUploadBanner(
                          state: _state,
                          onRetryCamera: _takePhoto,
                          onRetryGallery: _pickFromGallery,
                        ),
                        _UploadActions(
                          disabled: _isBlocked,
                          uploading: _state == PhotoUploadViewState.uploading,
                          maxReached: _photos.length >= _maxPhotos,
                          onCamera: _takePhoto,
                          onGallery: _pickFromGallery,
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        _UploadedPhotosSection(
                          photos: _photos,
                          photoIsFromCamera: _photoIsFromCamera,
                          maxPhotos: _maxPhotos,
                          onRemovePhoto: _removePhoto,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const _PhotoTipsCard(),
                        const SizedBox(height: AppSpacing.lg),
                        _PhotoActionsCard(
                          enabled:
                              !_isBlocked &&
                              _state != PhotoUploadViewState.uploading &&
                              _hasMinimumPhotos,
                          photoCount: _photos.length,
                          minPhotos: _minPhotos,
                          onContinue: _openReview,
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: CivicTopBar(
              title: 'Upload Photos',
              showNotifications: false,
              onBack: () => Navigator.of(context).maybePop(),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepProgress extends StatelessWidget {
  const _StepProgress();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('Step 4 of 6', style: theme.textTheme.labelLarge),
            const Spacer(),
            Text(
              '65% complete',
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
            value: 0.65,
            minHeight: 8,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
          ),
        ),
      ],
    );
  }
}

class _PhotoUploadBanner extends StatelessWidget {
  const _PhotoUploadBanner({
    required this.state,
    required this.onRetryCamera,
    required this.onRetryGallery,
  });

  final PhotoUploadViewState state;
  final VoidCallback onRetryCamera;
  final VoidCallback onRetryGallery;

  @override
  Widget build(BuildContext context) {
    VoidCallback? action;
    String? actionLabel;

    final data = switch (state) {
      PhotoUploadViewState.empty => null,
      PhotoUploadViewState.uploadComplete => (
        AppIcons.success,
        AppColors.success,
        'Photos added',
        'Photos are ready for this report.',
      ),
      PhotoUploadViewState.cameraPermission => (
        AppIcons.permissionDenied,
        AppColors.warning,
        'Camera permission required',
        'Allow camera access to take a new report photo.',
      ),
      PhotoUploadViewState.cameraDenied => (
        AppIcons.permissionDenied,
        AppColors.error,
        'Camera access denied',
        'Try again to show the camera permission request.',
      ),
      PhotoUploadViewState.galleryPermission => (
        AppIcons.permissionDenied,
        AppColors.warning,
        'Gallery permission required',
        'Allow gallery access to attach existing photos.',
      ),
      PhotoUploadViewState.galleryDenied => (
        AppIcons.permissionDenied,
        AppColors.error,
        'Gallery access denied',
        'Try again to show the gallery permission request.',
      ),
      PhotoUploadViewState.uploading => (
        AppIcons.upload,
        AppColors.primary,
        'Uploading photos',
        'Keep the app open while the photos are added.',
      ),
      PhotoUploadViewState.uploadFailed => (
        AppIcons.uploadFailed,
        AppColors.error,
        'Upload failed',
        'Try again or continue without photos.',
      ),
      PhotoUploadViewState.offline => (
        AppIcons.offline,
        AppColors.warning,
        'You are offline',
        'Photos will be saved with the draft until connection returns.',
      ),
    };

    if (data == null) return const SizedBox.shrink();
    if (state == PhotoUploadViewState.cameraDenied) {
      action = onRetryCamera;
      actionLabel = 'Try Again';
    } else if (state == PhotoUploadViewState.galleryDenied) {
      action = onRetryGallery;
      actionLabel = 'Try Again';
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: _InlineState(
        icon: data.$1,
        color: data.$2,
        title: data.$3,
        message: data.$4,
        actionLabel: actionLabel,
        onAction: action,
      ),
    );
  }
}

class _UploadActions extends StatelessWidget {
  const _UploadActions({
    required this.disabled,
    required this.uploading,
    required this.maxReached,
    required this.onCamera,
    required this.onGallery,
  });

  final bool disabled;
  final bool uploading;
  final bool maxReached;
  final VoidCallback onCamera;
  final VoidCallback onGallery;

  @override
  Widget build(BuildContext context) {
    final blocked = disabled || uploading || maxReached;

    return Row(
      children: [
        Expanded(
          child: PressScale(
            child: OutlinedButton.icon(
              onPressed: blocked ? null : onGallery,
              icon: const Icon(AppIcons.upload),
              label: Text(maxReached ? 'Max reached' : 'Gallery'),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: PressScale(
            child: FilledButton.icon(
              onPressed: blocked ? null : onCamera,
              icon: const Icon(AppIcons.camera),
              label: Text(maxReached ? 'Max reached' : 'Take Photo'),
            ),
          ),
        ),
      ],
    );
  }
}

class _UploadedPhotosSection extends StatelessWidget {
  const _UploadedPhotosSection({
    required this.photos,
    required this.photoIsFromCamera,
    required this.maxPhotos,
    required this.onRemovePhoto,
  });

  final List<XFile> photos;
  final List<bool> photoIsFromCamera;
  final int maxPhotos;
  final ValueChanged<XFile> onRemovePhoto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasPhotos = photos.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Uploaded Photos',
                style: theme.textTheme.titleLarge,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              '${photos.length} / $maxPhotos photos',
              style: theme.textTheme.labelMedium?.copyWith(
                color: AppSemanticColors.of(context).actionText,
                fontWeight: AppFontWeight.semiBold,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        if (hasPhotos)
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth < 360 ? 2 : 3;
              final gap = AppSpacing.sm * (columns - 1);
              final itemWidth = (constraints.maxWidth - gap) / columns;

              return Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (var index = 0; index < photos.length; index++)
                    SizedBox(
                      width: itemWidth,
                      child: _PhotoPreview(
                        key: ValueKey(
                          'photo-${photos[index].path}-'
                          '${photoIsFromCamera[index] ? 'camera' : 'gallery'}',
                        ),
                        photo: photos[index],
                        onPreview: () => EvidenceImageViewer.openGallery(
                          context,
                          photos.map((photo) => photo.path).toList(),
                          initialIndex: index,
                        ),
                        onRemove: () => onRemovePhoto(photos[index]),
                      ),
                    ),
                ],
              );
            },
          )
        else
          CivicGlassCard(
            child: Row(
              children: [
                const Icon(AppIcons.imageUnavailable),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'No photo selected yet.',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({
    super.key,
    required this.photo,
    required this.onRemove,
    required this.onPreview,
  });

  final XFile photo;
  final VoidCallback onRemove;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AspectRatio(
      aspectRatio: 1,
      child: ClipRRect(
        borderRadius: AppRadius.allLg,
        child: Stack(
          fit: StackFit.expand,
          children: [
            InkWell(
              onTap: onPreview,
              child: Image.file(
                File(photo.path),
                semanticLabel: 'Preview attached photo',
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                  ),
                  child: const Center(child: Icon(AppIcons.imageUnavailable)),
                ),
              ),
            ),
            Positioned(
              top: AppSpacing.xs,
              right: AppSpacing.xs,
              child: Material(
                color: theme.colorScheme.surface.withValues(alpha: 0.9),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onRemove,
                  child: const SizedBox.square(
                    dimension: 28,
                    child: Icon(AppIcons.close, size: AppIconSize.sm),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoTipsCard extends StatelessWidget {
  const _PhotoTipsCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tips = [
      'Capture the full issue and nearby landmark.',
      'Keep the photo clear and well lit.',
      'Avoid faces, plates, or private information.',
      'Use more than one angle when helpful.',
    ];

    return CivicGlassCard(
      backgroundColor: AppColors.primary.withValues(alpha: 0.08),
      borderRadius: AppRadius.allXl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                AppIcons.info,
                color: AppSemanticColors.of(context).actionText,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text('Photography Tips', style: theme.textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          for (final tip in tips) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  AppIcons.success,
                  size: AppIconSize.sm,
                  color: AppColors.success,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(tip, style: theme.textTheme.bodySmall)),
              ],
            ),
            if (tip != tips.last) const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}

class _PhotoActionsCard extends StatelessWidget {
  const _PhotoActionsCard({
    required this.enabled,
    required this.photoCount,
    required this.minPhotos,
    required this.onContinue,
  });

  final bool enabled;
  final int photoCount;
  final int minPhotos;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remaining = minPhotos - photoCount;
    final meetsMinimum = remaining <= 0;

    return CivicGlassCard(
      borderRadius: AppRadius.allXl,
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: PressScale(
              child: FilledButton.icon(
                onPressed: enabled ? onContinue : null,
                icon: const Icon(AppIcons.chevronRight),
                label: const Text('Continue'),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            meetsMinimum
                ? 'Review your title, category, and GPS location before submitting.'
                : 'At least $minPhotos photos required as evidence — '
                      '$remaining more needed.',
            style: theme.textTheme.labelSmall?.copyWith(
              color: meetsMinimum
                  ? theme.colorScheme.onSurfaceVariant
                  : AppColors.warning,
              fontWeight: meetsMinimum ? null : AppFontWeight.semiBold,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _InlineState extends StatelessWidget {
  const _InlineState({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: AppRadius.allMd,
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppSemanticColors.of(context).foregroundFor(color)),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(message, style: theme.textTheme.bodySmall),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PressScale(
                      child: TextButton.icon(
                        onPressed: onAction,
                        icon: const Icon(AppIcons.permissionDenied),
                        label: Text(actionLabel!),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
