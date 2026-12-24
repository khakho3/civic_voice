import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../models/region.dart';
import '../../../models/report_category.dart';
import '../../../services/api_client.dart';
import '../../../services/gideon_service.dart';
import '../../../services/app_cache_service.dart';
import '../../../services/maintenance_status_service.dart';
import '../../../widgets/civic_bottom_sheet.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/validation_attention.dart';
import '../controllers/location_picker_controller.dart';
import '../models/location.dart';
import '../models/report_draft.dart';
import '../services/nearby_reports_service.dart';
import '../services/report_category_classifier.dart';
import '../services/report_duplicates_service.dart';
import '../services/report_submission_store.dart';
import '../widgets/nearby_seconding_card.dart';
import '../widgets/report_details_step.dart';
import '../widgets/report_duplicates_sheet.dart';
import 'citizen_tab_routes.dart';
import 'location_picker_screen.dart';
import 'photo_upload_screen.dart';
import 'report_tracking_screen.dart';
import 'review_report_screen.dart';
import '../../../widgets/app_message.dart';

/// Create Report: Photo, Place, Details, Review on one page (Figma's four
/// steps). Every step works on one saved draft, so leaving, restarting the
/// app or going back and forth loses nothing.
class CreateReportScreen extends StatefulWidget {
  const CreateReportScreen({
    super.key,
    this.returnToReports = false,
    this.resumeAt,
    this.duplicates,
    this.confirmDuplicate,
    this.createPicker,
    this.submitReport,
    this.suggestCategory,
  });

  static const String routeName = '/citizen/create-report';

  /// True only when My Reports remains directly below this page, so
  /// discarding returns to it instead of recreating it.
  final bool returnToReports;

  /// Opens this step, or the first one before it that isn't filled in yet.
  final ReportDraftStep? resumeAt;
  final ReportDuplicatesService? duplicates;
  final Future<void> Function(NearbySecondingReport)? confirmDuplicate;

  /// Test seams. The app uses the phone's own location and the API.
  final LocationPickerController Function(Location? initial)? createPicker;
  final ReportSubmitter? submitReport;
  final CategorySuggester? suggestCategory;

  @override
  State<CreateReportScreen> createState() => _CreateReportScreenState();
}

class _CreateReportScreenState extends State<CreateReportScreen>
    with WidgetsBindingObserver {
  late final TextEditingController _title;
  late final TextEditingController _description;
  late List<XFile> _photos;
  late List<bool> _photoIsFromCamera;
  Location? _location;

  /// How exact the phone's own position was, when the pin is that position.
  double? _pinAccuracy;

  /// The category the person tapped. Null while it follows their words.
  ReportCategory? _chosenCategory;

  /// The words Gideon was asked about, and its answer for them. No answer
  /// leaves the automatic rules in charge.
  String? _gideonWords;
  ReportCategory? _gideonCategory;

  String get _words => ReportDraft.wordsOf(_title.text, _description.text);

  CategoryOrigin get _categoryOrigin => _chosenCategory != null
      ? CategoryOrigin.picked
      : _gideonCategory != null && _gideonWords == _words
      ? CategoryOrigin.gideon
      : CategoryOrigin.rules;

  LocationPickerController? _pickerOrNull;
  LocationPickerController get _picker => _pickerOrNull ??=
      widget.createPicker?.call(_location) ??
      LocationPickerController(initialLocation: _location);

  var _step = ReportDraftStep.photos;

  /// Photos opened from the last step go straight back there.
  bool _editingPhotos = false;

  bool _checkingSubmission = true;
  String? _recoveryError;
  bool _showErrors = false;
  bool _checkingDuplicates = false;
  bool _discarding = false;

  Timer? _draftSaveTimer;
  int _draftRevision = 0;
  late final int _draftClearGeneration;
  late final String? _owner;
  late final int _session;

  AppCacheService get _cache => AppCacheService.instance;
  bool get _sameSession =>
      _owner == _cache.activeAccountId && _session == _cache.sessionGeneration;
  bool get _reportsPaused =>
      MaintenanceStatusService.instance.intake.value.reportsPaused;

  /// Within the limits as they are now: a Super Admin can lower the maximum
  /// while a draft is open.
  bool get _enoughPhotos {
    final limits = MaintenanceStatusService.instance.evidenceLimits.value;
    return _photos.length >= limits.minReportPhotos &&
        _photos.length <= limits.maxReportPhotos;
  }

  bool get _titleReady =>
      _title.text.trim().length >= ReportTextLimits.minTitle;

  ReportCategory get _category => switch (_categoryOrigin) {
    CategoryOrigin.picked => _chosenCategory!,
    CategoryOrigin.gideon => _gideonCategory!,
    CategoryOrigin.rules => ReportCategoryClassifier.classify(
      title: _title.text,
      description: _description.text,
    ),
  };

  /// Asks once for these words. Never blocks: no answer in time means the
  /// automatic category stays.
  Future<void> _askGideon() async {
    final words = _words;
    if (_chosenCategory != null || _gideonWords == words) return;
    final answer =
        await (widget.suggestCategory ??
            GideonService.instance.suggestCategory)(
          _title.text.trim(),
          _description.text.trim(),
        );
    if (!mounted || !_sameSession) return;
    setState(() {
      _gideonWords = words;
      _gideonCategory = answer;
    });
  }

  void _pickCategory(ReportCategory value) {
    _chosenCategory = value;
    _changed();
  }

  @override
  void initState() {
    super.initState();
    _owner = _cache.activeAccountId;
    _session = _cache.sessionGeneration;
    _draftClearGeneration = _cache.reportDraftClearGeneration;
    final draft = _cache.reportDraft ?? ReportDraft.empty;
    _title = TextEditingController(text: draft.title);
    _description = TextEditingController(text: draft.description);
    _photos = draft.photoPaths.map(XFile.new).toList();
    _photoIsFromCamera = List.of(draft.photoIsFromCamera);
    final category = ReportCategory.values
        .where((value) => value.label == draft.category)
        .firstOrNull;
    _gideonWords = draft.gideonWords;
    if (draft.categoryOrigin == CategoryOrigin.picked) {
      _chosenCategory = category;
    } else if (draft.categoryOrigin == CategoryOrigin.gideon) {
      _gideonCategory = category;
    }
    if (draft.latitude != null && draft.longitude != null) {
      _location = Location(
        formattedAddress: draft.location,
        latitude: draft.latitude!,
        longitude: draft.longitude!,
        locality: draft.community,
        administrativeArea: draft.region?.label ?? '',
        country: 'Ghana',
        assembly: draft.assembly,
      );
    }
    WidgetsBinding.instance.addObserver(this);
    unawaited(_checkSubmission());
    unawaited(_readCategoryRules());
  }

  /// Nobody waits for these: the rules the app ships with do until then.
  Future<void> _readCategoryRules() async {
    final read = await ReportCategoryClassifier.load(() async {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      return token == null
          ? null
          : ApiClient.instance.reportCategoryRules(idToken: token);
    });
    if (read && mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rememberStep();
  }

  /// The step a restarted app opens. Another page on top clears it, so it is
  /// written again whenever this page is back on top.
  void _rememberStep() {
    if (ModalRoute.of(context)?.isCurrent == true && _sameSession) {
      unawaited(_cache.setActiveReportStep(_step));
    }
  }

  void _show(ReportDraftStep step) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _step = step);
    _rememberStep();
  }

  Future<void> _checkSubmission() async {
    try {
      final pending = _owner == null
          ? null
          : await ReportSubmissionStore.instance.pending(_owner);
      if (!mounted || !_sameSession) return;
      if (pending != null) {
        await Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: ReviewReportScreen.routeName),
            builder: (_) => ReviewReportScreen.recover(pending),
          ),
        );
        return;
      }
      setState(() => _checkingSubmission = false);
      final wanted = widget.resumeAt;
      if (wanted == null) return;
      final firstOpen = !_enoughPhotos
          ? ReportDraftStep.photos
          : _location == null
          ? ReportDraftStep.place
          : !_titleReady
          ? ReportDraftStep.details
          : ReportDraftStep.review;
      _show(wanted.index < firstOpen.index ? wanted : firstOpen);
    } catch (_) {
      if (mounted && _sameSession) {
        setState(() {
          _checkingSubmission = false;
          _recoveryError =
              'A previous submission needs recovery. Check My Reports before creating another report.';
        });
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _draftSaveTimer?.cancel();
    unawaited(_saveDraft());
    _pickerOrNull?.dispose();
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_saveDraft());
    }
  }

  ReportDraft _draft() {
    final location = _location;
    final area = location?.administrativeArea ?? '';
    final saved = _cache.reportDraft;
    return ReportDraft(
      title: _title.text.trim(),
      description: _description.text.trim(),
      category: _category.label,
      categoryOrigin: _categoryOrigin,
      gideonWords: _gideonWords,
      location: location?.formattedAddress ?? '',
      community: location == null || location.locality.isNotEmpty
          ? location?.locality ?? ''
          : area,
      latitude: location?.latitude,
      longitude: location?.longitude,
      region: Region.fromAdministrativeArea(area),
      assembly: location?.assembly,
      // The photo step saves its own copies of the photos.
      photoPaths: saved?.photoPaths ?? const [],
      photoIsFromCamera: saved?.photoIsFromCamera ?? const [],
    );
  }

  Future<void> _saveDraft() async {
    // Sending a report clears its draft while this page may still be open.
    // Never bring those finished fields back.
    if (!_sameSession ||
        _checkingSubmission ||
        _recoveryError != null ||
        _draftClearGeneration != _cache.reportDraftClearGeneration) {
      return;
    }
    final draft = _draft();
    if (draft.isEmpty && _cache.reportDraft == null) return;
    await _cache.saveReportDraft(draft);
  }

  void _changed() {
    _draftRevision++;
    _draftSaveTimer?.cancel();
    _draftSaveTimer = Timer(
      const Duration(milliseconds: 350),
      () => unawaited(_saveDraft()),
    );
    setState(() {});
  }

  void _say(String message) =>
      showAppMessage(context, message, tone: AppMessageTone.warning);

  void _leave() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      // Every entry opens this on top of the page the person came from.
      navigator.pop();
    } else {
      navigator.pushReplacement(citizenDashboardTabRoute(context));
    }
  }

  void _back() {
    if (_checkingDuplicates || _discarding) return;
    if (_editingPhotos && _enoughPhotos) {
      _editingPhotos = false;
      return _show(ReportDraftStep.review);
    }
    if (_step == ReportDraftStep.photos) return _leave();
    _show(ReportDraftStep.values[_step.index - 1]);
  }

  void _openMyReports() => Navigator.of(context).pushAndRemoveUntil(
    citizenReportsTabRoute(context),
    (route) => route.isFirst,
  );

  Future<void> _discardDraft() async {
    if (_discarding) return;
    setState(() => _discarding = true);
    try {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Discard this report draft?',
        message: 'Your unsaved details and selected photos will be removed.',
        confirmLabel: 'Discard',
        destructive: true,
      );
      if (!confirmed || !mounted || !_sameSession) return;
      _draftSaveTimer?.cancel();
      await _cache.clearReportDraft(expectedAccount: _owner);
      if (!mounted || !_sameSession) return;
      if (widget.returnToReports && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        _openMyReports();
      }
    } finally {
      if (mounted) setState(() => _discarding = false);
    }
  }

  void _photosChanged(List<XFile> photos, List<bool> fromCamera) =>
      setState(() {
        _photos = photos;
        _photoIsFromCamera = fromCamera;
      });

  void _photosDone(List<XFile> photos, List<bool> fromCamera) {
    _photosChanged(photos, fromCamera);
    final next = _editingPhotos && _enoughPhotos
        ? ReportDraftStep.review
        : ReportDraftStep.place;
    _editingPhotos = false;
    _show(next);
  }

  void _placeDone(Location location) {
    _location = location;
    _pinAccuracy = _picker.accuracyMeters;
    _changed();
    _show(ReportDraftStep.details);
  }

  Future<void> _detailsDone() async {
    if (_checkingDuplicates) return;
    if (!_titleReady) {
      setState(() => _showErrors = true);
      ValidationAttention.firstError(context);
      return;
    }
    if (_location == null) return _show(ReportDraftStep.place);
    setState(() => _checkingDuplicates = true);
    try {
      final revision = _draftRevision;
      await _askGideon();
      if (!mounted || !_sameSession) return;
      final draft = _draft();
      await _cache.saveReportDraft(draft);
      // While new reports are paused, the check still runs so a person can
      // confirm an existing issue; only continuing to a new report waits.
      final paused = _reportsPaused;
      var candidates = <ReportDuplicateCandidate>[];
      try {
        candidates = await (widget.duplicates ?? ReportDuplicatesService())
            .suggest(draft, accuracy: _pinAccuracy);
      } catch (_) {
        // The check only helps. It never blocks a report or drops the draft.
        if (mounted && _sameSession && revision == _draftRevision) {
          _say(
            paused
                ? 'Similar reports could not be checked. Your draft is saved for when new reports open again.'
                : 'Similar reports could not be checked. You can continue with your report.',
          );
        }
      }
      if (!mounted || !_sameSession) return;
      setState(() => _checkingDuplicates = false);
      if (revision != _draftRevision) {
        return _say(
          'Report details changed. Continue again to check the updated issue.',
        );
      }
      if (candidates.isNotEmpty) {
        final decision = await showCivicBottomSheet<DuplicateDecision>(
          context: context,
          isScrollControlled: true,
          enableDrag: false,
          builder: (_) => ReportDuplicatesSheet(
            candidates: candidates,
            confirm: widget.confirmDuplicate ?? NearbyReportsService().confirm,
            newReportsPaused: paused,
          ),
        );
        if (!mounted ||
            !_sameSession ||
            revision != _draftRevision ||
            decision == null) {
          return;
        }
        if (decision.choice == DuplicateChoice.ownReport) {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  ReportTrackingScreen(reportId: decision.candidate!.report.id),
            ),
          );
          return;
        }
        if (decision.choice == DuplicateChoice.seconded) {
          await _cache.clearReportDraft(expectedAccount: _owner);
          if (mounted && _sameSession) _openMyReports();
          return;
        }
      }
      if (_reportsPaused) {
        return _say(
          candidates.isEmpty
              ? 'No open reports match nearby. You can send yours once new reports open again.'
              : 'New reports are paused. Your draft is saved for when they open again.',
        );
      }
      if (!_enoughPhotos) {
        // Passed the first step while reports were paused.
        _editingPhotos = true;
        return _show(ReportDraftStep.photos);
      }
      _show(ReportDraftStep.review);
    } finally {
      if (mounted) setState(() => _checkingDuplicates = false);
    }
  }

  void _edit(ReportDraftStep step) {
    _editingPhotos = step == ReportDraftStep.photos;
    _show(step);
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingSubmission || _recoveryError != null) return _notReady();
    return switch (_step) {
      // Sending guards its own Back.
      ReportDraftStep.review => _review(),
      _ => PopScope(
        canPop: _step == ReportDraftStep.photos && !_editingPhotos,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: switch (_step) {
          ReportDraftStep.photos => PhotoUploadScreen(
            initialPhotos: _photos,
            initialPhotoIsFromCamera: _photoIsFromCamera,
            editing: _editingPhotos && _enoughPhotos,
            onChanged: _photosChanged,
            onContinue: _photosDone,
            onBack: _back,
            locked: _discarding,
            onDiscard: _photos.isEmpty && _draft().isEmpty
                ? null
                : _discardDraft,
            onMyReports: _openMyReports,
          ),
          ReportDraftStep.place => LocationPickerScreen(
            picker: _picker,
            onContinue: _placeDone,
            onBack: _back,
          ),
          _ => ReportDetailsStep(
            title: _title,
            description: _description,
            category: _chosenCategory == null && _words.trim().isEmpty
                ? null
                : _category,
            categoryOrigin: _categoryOrigin,
            onCategory: _pickCategory,
            onChanged: _changed,
            showErrors: _showErrors,
            checking: _checkingDuplicates,
            onContinue: _detailsDone,
            onBack: _back,
            onMyReports: _openMyReports,
          ),
        },
      ),
    };
  }

  Widget _review() {
    final draft = _draft();
    return ReviewReportScreen(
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
      photos: _photos,
      photoIsFromCamera: _photoIsFromCamera,
      submitReport: widget.submitReport,
      onBack: _back,
      onEdit: _edit,
      onCategory: _pickCategory,
    );
  }

  Widget _notReady() => Scaffold(
    appBar: AppBar(title: const Text('Report an issue')),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: _recoveryError == null
            ? const Text('Checking previous submission…')
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_recoveryError!),
                  PressScale(
                    child: TextButton(
                      onPressed: () => Navigator.of(
                        context,
                      ).pushReplacement(citizenReportsTabRoute(context)),
                      child: const Text('My Reports'),
                    ),
                  ),
                ],
              ),
      ),
    ),
  );
}
