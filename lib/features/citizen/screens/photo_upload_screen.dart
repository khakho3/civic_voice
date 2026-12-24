import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../services/app_cache_service.dart';
import '../../../services/maintenance_status_service.dart';
import '../../../widgets/evidence_image_viewer.dart';
import '../../../widgets/info_button.dart';
import '../models/report_draft.dart';
import '../../../utils/report_steps.dart';
import '../services/gallery_photo_location.dart';
import '../widgets/create_report_frame.dart';
import '../widgets/reports_paused_notice.dart';
import '../../../widgets/app_message.dart';

enum _PhotoProblem { camera, gallery, failed }

/// Create Report step 1 (Figma 52:201).
class PhotoUploadScreen extends StatefulWidget {
  const PhotoUploadScreen({
    super.key,
    this.initialPhotos = const [],
    this.initialPhotoIsFromCamera = const [],
    this.onContinue,
    this.onBack,
    this.editing = false,
    this.onChanged,
    this.onDiscard,
    this.onMyReports,
    this.locked = false,
  });

  final List<XFile> initialPhotos;
  final List<bool> initialPhotoIsFromCamera;
  final void Function(List<XFile> photos, List<bool> fromCamera)? onContinue;
  final VoidCallback? onBack;

  /// Opened from the last step, so Back returns there instead of closing.
  final bool editing;
  final void Function(List<XFile> photos, List<bool> fromCamera)? onChanged;

  /// Null when there is nothing to discard.
  final VoidCallback? onDiscard;
  final VoidCallback? onMyReports;

  /// While the page asks if the draft should go.
  final bool locked;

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
  late final List<XFile> _photos;
  late final List<bool> _photoIsFromCamera;
  _PhotoProblem? _problem;
  bool _picking = false;
  Future<void> _saving = Future.value();

  @override
  void initState() {
    super.initState();
    _photos = List.of(widget.initialPhotos);
    _photoIsFromCamera = [
      for (var index = 0; index < _photos.length; index++)
        index < widget.initialPhotoIsFromCamera.length &&
            widget.initialPhotoIsFromCamera[index],
    ];
    unawaited(_recoverLostData());
  }

  /// Android may close the app while the camera is open.
  Future<void> _recoverLostData() async {
    try {
      final response = await _picker.retrieveLostData();
      if (!mounted || response.isEmpty) return;
      if (response.exception != null) {
        setState(() => _problem = _PhotoProblem.failed);
        return;
      }
      _add(response.files ?? [?response.file], fromCamera: false);
    } catch (_) {
      // Nothing to recover on this platform.
    }
  }

  Future<void> _takePhoto() => _pick(_PhotoProblem.camera, () async {
    final photo = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 82,
      maxWidth: 1600,
    );
    return [?photo];
  });

  Future<void> _pickFromGallery() => _pick(_PhotoProblem.gallery, () async {
    await GalleryPhotoLocation.prepare();
    if (!mounted) return const [];
    final remaining = _maxPhotos - _photos.length;
    if (remaining == 1) {
      // The multi-image picker refuses a limit of one.
      final photo = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 82,
        maxWidth: 1600,
      );
      return [?photo];
    }
    return _picker.pickMultiImage(
      imageQuality: 82,
      maxWidth: 1600,
      limit: remaining,
    );
  });

  Future<void> _pick(
    _PhotoProblem denied,
    Future<List<XFile>> Function() pick,
  ) async {
    if (_picking || _photos.length >= _maxPhotos) return;
    setState(() {
      _picking = true;
      _problem = null;
    });
    try {
      final kept = await _withinSize(await pick());
      if (mounted) _add(kept, fromCamera: denied == _PhotoProblem.camera);
    } on PlatformException {
      if (mounted) setState(() => _problem = denied);
    } catch (_) {
      if (mounted) setState(() => _problem = _PhotoProblem.failed);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _add(List<XFile> photos, {required bool fromCamera}) {
    final room = _maxPhotos - _photos.length;
    if (room <= 0) return;
    final kept = photos.take(room).toList();
    if (kept.isEmpty) return;
    setState(() {
      _photos.addAll(kept);
      _photoIsFromCamera.addAll(List.filled(kept.length, fromCamera));
    });
    _changed();
  }

  /// Leaves out photos over the size limit and says so. The API refuses
  /// them anyway; this saves the citizen a failed upload.
  Future<List<XFile>> _withinSize(List<XFile> photos) async {
    final maxBytes = _limits.maxPhotoBytes;
    final kept = <XFile>[
      for (final photo in photos)
        if (await photo.length() <= maxBytes) photo,
    ];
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

  void _removePhoto(int index) {
    setState(() {
      _photos.removeAt(index);
      _photoIsFromCamera.removeAt(index);
    });
    _changed();
  }

  void _changed() {
    widget.onChanged?.call(List.of(_photos), List.of(_photoIsFromCamera));
    _saving = _saving.then((_) => _persistPhotos());
  }

  Future<void> _persistPhotos() async {
    final cache = AppCacheService.instance;
    try {
      await cache.saveReportPhotos(
        (cache.reportDraft ?? ReportDraft.empty).copyWith(
          photoIsFromCamera: List.of(_photoIsFromCamera),
        ),
        [for (final photo in _photos) photo.path],
      );
    } catch (_) {
      // The photos stay on this page; only the saved draft lacks them.
    }
  }

  Future<void> _continue() async {
    await _saving;
    if (!mounted) return;
    widget.onContinue?.call(List.of(_photos), List.of(_photoIsFromCamera));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      MaintenanceStatusService.instance.evidenceLimits,
      MaintenanceStatusService.instance.intake,
    ]),
    builder: (context, _) => _step(context),
  );

  Widget _step(BuildContext context) {
    final theme = Theme.of(context);
    final intake = MaintenanceStatusService.instance.intake.value;
    // A Super Admin can lower the maximum while a draft is open.
    final enough = _photos.length >= _minPhotos && _photos.length <= _maxPhotos;
    final problem = _problem;
    return CreateReportFrame(
      step: ReportDraftStep.photos,
      heading: 'Add photos',
      line:
          'Add ${photoRange(_minPhotos, _maxPhotos)} clear photos. '
          'Avoid faces, number plates and private details.',
      info: InfoButton(
        title: 'Good photos',
        newKey: 'report_photos',
        message: 'Show the whole issue and a nearby landmark.',
        items: [
          'Keep it clear and well lit.',
          'Use more than one angle if it helps.',
          'Wait for people to move, or step closer to the problem, so no '
              'faces or number plates show.',
          'Up to ${_limits.maxPhotoSizeMb} MB each. Photos upload when you '
              'send the report.',
          'Your draft stays on this device until you send or discard it.',
        ],
      ),
      closes: !widget.editing,
      onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
      secondary: widget.onDiscard == null ? null : 'Discard draft',
      onSecondary: widget.locked ? null : widget.onDiscard,
      actionLabel: 'Continue',
      // While new reports are paused, a person can still go on to check for
      // an existing report, which needs no photos.
      onAction: _picking || widget.locked || !(enough || intake.reportsPaused)
          ? null
          : _continue,
      children: [
        if (intake.reportsPaused) ...[
          ReportsPausedNotice(status: intake, onMyReports: widget.onMyReports),
          const SizedBox(height: AppSpacing.md),
        ],
        if (problem != null) ...[
          CreateReportNotice(
            icon: problem == _PhotoProblem.failed
                ? AppIcons.uploadFailed
                : AppIcons.permissionDenied,
            error: true,
            message: switch (problem) {
              _PhotoProblem.camera => 'CivicVoice can\'t use the camera.',
              _PhotoProblem.gallery => 'CivicVoice can\'t open your photos.',
              _PhotoProblem.failed => 'The photo could not be added.',
            },
            actionLabel: problem == _PhotoProblem.failed ? null : 'Try again',
            onAction: problem == _PhotoProblem.camera
                ? _takePhoto
                : _pickFromGallery,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = AppSpacing.sm + AppSpacing.xs;
            final columns = constraints.maxWidth >= 560 ? 4 : 2;
            final side = (constraints.maxWidth - gap * (columns - 1)) / columns;
            final canAdd = _photos.length < _maxPhotos;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                if (canAdd) ...[
                  _AddTile(
                    side: side,
                    icon: AppIcons.camera,
                    label: 'Take a photo',
                    onTap: _picking ? null : _takePhoto,
                  ),
                  _AddTile(
                    side: side,
                    icon: AppIcons.upload,
                    label: 'Choose photos',
                    onTap: _picking ? null : _pickFromGallery,
                  ),
                ],
                for (final (index, photo) in _photos.indexed)
                  SizedBox.square(
                    key: ValueKey(
                      'photo-${photo.path}-'
                      '${_photoIsFromCamera[index] ? 'camera' : 'gallery'}',
                    ),
                    dimension: side,
                    child: _PhotoPreview(
                      photo: photo,
                      onPreview: () => EvidenceImageViewer.openGallery(
                        context,
                        [for (final photo in _photos) photo.path],
                        initialIndex: index,
                      ),
                      onRemove: () => _removePhoto(index),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          liveRegion: true,
          child: Text(
            photoCountNote(_photos.length, _minPhotos, _maxPhotos),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({
    required this.side,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final double side;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressScale(
      child: Semantics(
        button: true,
        enabled: onTap != null,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: side),
          child: SizedBox(
            width: side,
            child: CustomPaint(
              foregroundPainter: _DashedBorder(theme.colorScheme.outline),
              child: Material(
                color: theme.colorScheme.surface,
                borderRadius: AppRadius.allMd,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          icon,
                          color: AppSemanticColors.of(context).actionText,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelLarge,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(AppRadius.allMd.toRRect(Offset.zero & size).deflate(0.75));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 10) {
        canvas.drawPath(metric.extractPath(at, at + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder oldDelegate) => color != oldDelegate.color;
}

class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({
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
    return ClipRRect(
      borderRadius: AppRadius.allMd,
      child: Stack(
        fit: StackFit.expand,
        children: [
          InkWell(
            onTap: onPreview,
            child: Image.file(
              File(photo.path),
              semanticLabel: 'Preview attached photo',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => ColoredBox(
                color: theme.colorScheme.surfaceContainerHighest,
                child: const Center(child: Icon(AppIcons.imageUnavailable)),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              tooltip: 'Remove photo',
              onPressed: onRemove,
              icon: DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface.withValues(alpha: 0.9),
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(
                  dimension: 28,
                  child: Icon(AppIcons.close, size: AppIconSize.sm),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
