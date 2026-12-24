import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/widgets/steady_keyboard.dart';
import '../../../widgets/trust_standing.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../services/api_client.dart';
import '../../../services/maintenance_status_service.dart';
import '../../../services/app_cache_service.dart';
import '../../../services/nearby_reports_preference.dart';
import '../../../utils/time_greeting.dart';
import '../widgets/civic_glass_card.dart';
import '../widgets/civic_status_panel.dart';
import '../models/citizen_profile.dart';
import '../models/civic_report.dart';
import '../models/dashboard_view_state.dart';
import '../services/dashboard_state_service.dart';
import '../services/location_service.dart';
import '../services/nearby_reports_service.dart';
import '../services/profile_crud_service.dart';
import '../services/report_crud_service.dart';
import '../../../widgets/civic_bottom_sheet.dart';
import '../../../widgets/glass_dialog_backdrop.dart';
import '../../../widgets/stat_tile.dart';
import '../../../widgets/status_badge.dart';
import '../widgets/civic_app_chrome.dart';
import '../widgets/nearby_seconding_card.dart';
import '../widgets/nearby_reports_sheet.dart';
import '../widgets/near_you_section.dart';
import 'citizen_tab_routes.dart';
import 'report_tracking_screen.dart';
import 'package:civic_voice/core/widgets/press_scale.dart';
import '../../../widgets/app_message.dart';
import '../../../services/startup_connection.dart';
import '../../../widgets/service_problem_view.dart';

typedef NearbySecondingLoader =
    Future<List<NearbySecondingReport>> Function(
      double latitude,
      double longitude,
    );
typedef NearbySecondingConfirmer = Future<void> Function(String reportId);

class CitizenDashboardScreen extends StatefulWidget {
  const CitizenDashboardScreen({
    super.key,
    this.initialState = DashboardViewState.empty,
    this.locationService = const LocationService(),
    this.nearbySecondingLoader,
    this.nearbySecondingConfirmer,
    this.onLocationSetupFinished,
  });

  static const String routeName = '/citizen/dashboard';

  final DashboardViewState initialState;
  final LocationService locationService;
  final NearbySecondingLoader? nearbySecondingLoader;
  final NearbySecondingConfirmer? nearbySecondingConfirmer;
  final Future<void> Function()? onLocationSetupFinished;

  @override
  State<CitizenDashboardScreen> createState() => _CitizenDashboardScreenState();
}

class _CitizenDashboardScreenState extends State<CitizenDashboardScreen>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;
  bool _locationDialogVisible = false;
  final DashboardStateService _dashboardStateService =
      DashboardStateService.instance;
  final ReportCrudService _reportCrudService = ReportCrudService.instance;
  final ProfileCrudService _profileCrudService = ProfileCrudService.instance;
  NearbySecondingReport? _nearbySecondingReport;
  bool _secondingBusy = false;
  bool _loadingNearbySeconding = false;

  // Home's Near you: every open report nearby (not only the one the
  // confirm card asks about) and the fix they were found from.
  NearYouStatus _nearYouStatus = NearYouStatus.loading;
  List<NearbySecondingReport> _nearbyReports = const [];
  double? _nearbyOriginLatitude;
  double? _nearbyOriginLongitude;

  void _setNearYou(NearYouStatus status) {
    if (mounted && _nearYouStatus != status) {
      setState(() => _nearYouStatus = status);
    }
  }

  @override
  void initState() {
    super.initState();
    _dashboardStateService.setState(widget.initialState);
    WidgetsBinding.instance.addObserver(this);
    AppCacheService.instance.nearbyReportsEnabled.addListener(
      _nearbyReportsSwitched,
    );
  }

  bool _startedLocationSetup = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_startedLocationSetup || ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          _startedLocationSetup ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      _startedLocationSetup = true;
      unawaited(_profileCrudService.refreshStanding());
      unawaited(NearbyReportsPreference.instance.sync());
      // Behind the maintenance page Home doesn't ask for anything.
      await _checkLocationAccess(
        requestPermission:
            !MaintenanceStatusService.instance.status.value.maintenanceMode,
      );
      if (mounted && !_locationDialogVisible) {
        await widget.onLocationSetupFinished?.call();
      }
    });
  }

  @override
  void dispose() {
    AppCacheService.instance.nearbyReportsEnabled.removeListener(
      _nearbyReportsSwitched,
    );
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _startedLocationSetup &&
        ModalRoute.of(context)?.isCurrent != false) {
      _resumeLocationSetup();
    }
  }

  /// Switched here in Profile, or on another device. Turned on, Home looks
  /// around only if this phone already allows location; otherwise Near you
  /// shows its usual ask.
  void _nearbyReportsSwitched() {
    if (!mounted) return;
    final enabled = AppCacheService.instance.nearbySecondingEnabled;
    setState(() {
      if (!enabled) _nearbySecondingReport = null;
    });
    if (enabled &&
        _startedLocationSetup &&
        (_nearYouStatus == NearYouStatus.loading ||
            _nearYouStatus == NearYouStatus.loaded)) {
      unawaited(_loadNearbySeconding());
    }
  }

  Future<void> _resumeLocationSetup() async {
    unawaited(NearbyReportsPreference.instance.sync());
    await _checkLocationAccess(requestPermission: false);
    if (mounted && !_locationDialogVisible) {
      await widget.onLocationSetupFinished?.call();
    }
  }

  Future<void> _checkLocationAccess({required bool requestPermission}) async {
    try {
      final status = await widget.locationService.checkAccessStatus(
        requestPermission: requestPermission,
      );
      if (!mounted) return;

      _setNearYou(switch (status) {
        LocationAccessStatus.gpsDisabled => NearYouStatus.gpsOff,
        LocationAccessStatus.permissionDenied => NearYouStatus.ask,
        LocationAccessStatus.permissionDeniedForever => NearYouStatus.blocked,
        LocationAccessStatus.unavailable => NearYouStatus.failed,
        LocationAccessStatus.ready => NearYouStatus.loading,
      });
      switch (status) {
        case LocationAccessStatus.gpsDisabled:
          _showLocationDialog(
            title: 'Turn on Location',
            message:
                'CivicVoice needs your phone location to show nearby reports and capture accurate report GPS.',
            actionLabel: 'Turn On Location',
            onAction: widget.locationService.openLocationSettings,
          );
        case LocationAccessStatus.permissionDenied:
          _dashboardStateService.setState(
            DashboardViewState.permissionRequired,
          );
          _showLocationDialog(
            title: 'Allow Location',
            message:
                'Please allow location permission so CivicVoice can attach GPS to your civic reports.',
            actionLabel: 'Allow Location',
            onAction: () => _checkLocationAccess(requestPermission: true),
          );
        case LocationAccessStatus.permissionDeniedForever:
          _dashboardStateService.setState(
            DashboardViewState.permissionRequired,
          );
          _showLocationDialog(
            title: 'Location Blocked',
            message:
                'Location permission is blocked. Open app settings and allow location access.',
            actionLabel: 'Open Settings',
            onAction: widget.locationService.openAppSettings,
          );
        case LocationAccessStatus.ready:
          if (_dashboardStateService.state.value ==
              DashboardViewState.permissionRequired) {
            final restoredState =
                widget.initialState == DashboardViewState.permissionRequired
                ? DashboardViewState.empty
                : widget.initialState;
            _dashboardStateService.setState(restoredState);
          }
          await _loadNearbySeconding();
        case LocationAccessStatus.unavailable:
        // Transient — leave dashboard state as-is; the next resume or
        // manual retry will re-check.
      }
    } catch (_) {
      // In tests or unsupported platforms the plugin can be unavailable; keep
      // the dashboard usable instead of blocking the app.
      _setNearYou(NearYouStatus.failed);
    }
  }

  Future<void> _loadNearbySeconding() async {
    if (_loadingNearbySeconding ||
        !AppCacheService.instance.nearbySecondingEnabled) {
      return;
    }
    _loadingNearbySeconding = true;
    final account = AppCacheService.instance.activeAccountId;
    try {
      final override = widget.nearbySecondingLoader;
      List<NearbySecondingReport> reports;
      double originLatitude, originLongitude;
      if (override != null) {
        final location = await widget.locationService.requestCurrentPosition();
        final position = location.position;
        if (location.status != LocationAccessStatus.ready || position == null) {
          _setNearYou(NearYouStatus.failed);
          return;
        }
        if (!mounted || account != AppCacheService.instance.activeAccountId) {
          return;
        }
        reports = await override(position.latitude, position.longitude);
        originLatitude = position.latitude;
        originLongitude = position.longitude;
      } else {
        final found = await NearbyReportsService(
          locationService: widget.locationService,
        ).discoverAround();
        reports = found.reports;
        originLatitude = found.origin.latitude;
        originLongitude = found.origin.longitude;
      }
      if (!mounted ||
          account != AppCacheService.instance.activeAccountId ||
          !AppCacheService.instance.nearbySecondingEnabled) {
        return;
      }
      final seen = AppCacheService.instance.secondingSeenIds;
      NearbySecondingReport? next;
      for (final report in reports) {
        if (!seen.contains(report.id)) {
          next = report;
          break;
        }
      }
      if (mounted) {
        setState(() {
          _nearbySecondingReport = next;
          _nearbyReports = reports;
          _nearbyOriginLatitude = originLatitude;
          _nearbyOriginLongitude = originLongitude;
          _nearYouStatus = NearYouStatus.loaded;
        });
      }
    } catch (_) {
      // Nearby confirmation is optional; location/network failures must never
      // block or replace the citizen dashboard. Near you says so in place.
      _setNearYou(NearYouStatus.failed);
    } finally {
      _loadingNearbySeconding = false;
    }
  }

  /// Near you's own action for each location state.
  void _fixNearYou() {
    switch (_nearYouStatus) {
      case NearYouStatus.gpsOff:
        widget.locationService.openLocationSettings();
      case NearYouStatus.blocked:
        widget.locationService.openAppSettings();
      case NearYouStatus.ask || NearYouStatus.failed:
        _setNearYou(NearYouStatus.loading);
        _checkLocationAccess(requestPermission: true);
      case NearYouStatus.loading || NearYouStatus.loaded:
        break;
    }
  }

  Future<void> _openNearbySheet([NearbySecondingReport? report]) async {
    final service = NearbyReportsService(
      locationService: widget.locationService,
    );
    await showCivicBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => NearbyReportsSheet(
        load: service.discover,
        confirm: service.confirm,
        initialReportId: report?.id,
      ),
    );
    // A report backed in the sheet drops off the list.
    if (mounted) unawaited(_loadNearbySeconding());
  }

  Widget? _nearYouSection() {
    if (!AppCacheService.instance.nearbySecondingEnabled) return null;
    return NearYouSection(
      status: _nearYouStatus,
      reports: _nearbyReports,
      originLatitude: _nearbyOriginLatitude,
      originLongitude: _nearbyOriginLongitude,
      onOpen: _openNearbySheet,
      onSeeAll: _openNearbySheet,
      onFix: _fixNearYou,
      onReport: () =>
          Navigator.of(context).push(citizenCreateReportTabRoute(context)),
    );
  }

  Future<void> _dismissNearbySeconding() async {
    final report = _nearbySecondingReport;
    if (report == null) return;
    await AppCacheService.instance.markSecondingSeen(report.id);
    if (mounted) setState(() => _nearbySecondingReport = null);
  }

  Future<void> _confirmNearbySeconding() async {
    final report = _nearbySecondingReport;
    if (report == null || _secondingBusy) return;
    setState(() => _secondingBusy = true);
    var removeCard = false;
    final account = AppCacheService.instance.activeAccountId;
    try {
      final override = widget.nearbySecondingConfirmer;
      if (override != null) {
        await override(report.id);
      } else {
        await NearbyReportsService(
          locationService: widget.locationService,
        ).confirm(report);
      }
      if (!mounted || account != AppCacheService.instance.activeAccountId) {
        return;
      }
      await AppCacheService.instance.markSecondingSeen(report.id);
      removeCard = true;
      if (!mounted) return;
      showAppMessage(
        context,
        'Thanks for confirming this report.',
        tone: AppMessageTone.success,
      );
    } on ApiException catch (error) {
      if (!mounted || account != AppCacheService.instance.activeAccountId) {
        return;
      }
      final uncertain =
          error.statusCode == 0 ||
          error.statusCode == 408 ||
          error.statusCode >= 500;
      if (uncertain) removeCard = true;
      if (error.statusCode == 409) {
        await AppCacheService.instance.markSecondingSeen(report.id);
        removeCard = true;
      }
      if (!mounted) return;
      showAppMessage(
        context,
        uncertain
            ? 'We could not verify this confirmation. Refresh Nearby Reports before trying again.'
            : error.message,
        tone: AppMessageTone.error,
      );
    } catch (_) {
      if (!mounted || account != AppCacheService.instance.activeAccountId) {
        return;
      }
      showAppMessage(
        context,
        'Could not confirm this report.',
        tone: AppMessageTone.error,
      );
    } finally {
      if (mounted) {
        setState(() {
          if (removeCard) _nearbySecondingReport = null;
          _secondingBusy = false;
        });
      }
    }
  }

  Future<void> _showLocationDialog({
    required String title,
    required String message,
    required String actionLabel,
    required Future<void> Function() onAction,
  }) async {
    if (_locationDialogVisible || !mounted) return;
    _locationDialogVisible = true;
    var continuing = false;

    await showDialog<void>(
      context: context,
      animationStyle: AppMotion.dialogAnimation(context),
      barrierDismissible: true,
      builder: (context) {
        return GlassDialogBackdrop(
          child: AlertDialog(
            icon: Icon(
              AppIcons.location,
              color: AppSemanticColors.of(context).actionText,
            ),
            title: Text(title),
            content: Text(message),
            actions: [
              PressScale(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Not Now'),
                ),
              ),
              PressScale(
                child: FilledButton(
                  onPressed: () async {
                    continuing = true;
                    Navigator.of(context).pop();
                    await onAction();
                    if (mounted && !_locationDialogVisible) {
                      await widget.onLocationSetupFinished?.call();
                    }
                  },
                  child: Text(actionLabel),
                ),
              ),
            ],
          ),
        );
      },
    );

    _locationDialogVisible = false;
    if (mounted && !continuing) await widget.onLocationSetupFinished?.call();
  }

  @override
  Widget build(BuildContext context) {
    final keyboardVisible = SteadyKeyboard.isOpen(context);
    final nav = CivicBottomNav(
      selectedIndex: _selectedIndex,
      onDestinationSelected: (index) {
        if (index == 1) {
          Navigator.of(context).push(citizenReportsTabRoute(context));
          return;
        }
        if (index == 2) {
          Navigator.of(context).push(citizenCreateReportTabRoute(context));
          return;
        }
        if (index == 3) {
          Navigator.of(context).push(citizenAlertsTabRoute(context));
          return;
        }
        if (index == 4) {
          Navigator.of(context).push(citizenProfileTabRoute(context));
          return;
        }
        setState(() => _selectedIndex = index);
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
              child: GhanaRefreshIndicator(
                onRefresh: () async {
                  await Future.wait<void>([
                    _reportCrudService.refresh(),
                    _profileCrudService.refreshStanding(),
                    NearbyReportsPreference.instance.sync(),
                  ]);
                },
                // CivicTopBar paints on top of this Positioned.fill (a later
                // sibling in the outer Stack), so without this the pull
                // indicator would grow in from behind it, invisible until it
                // grew past the header's own height.
                topOffset: civicContentPadding(context).top,
                child: ValueListenableBuilder<DashboardViewState>(
                  valueListenable: _dashboardStateService.state,
                  builder: (context, dashboardState, _) {
                    return ValueListenableBuilder<CitizenProfile>(
                      valueListenable: _profileCrudService.profile,
                      builder: (context, profile, _) {
                        return ListenableBuilder(
                          listenable: Listenable.merge([
                            _reportCrudService.reports,
                            _reportCrudService.load,
                            StartupConnection.instance.unreachable,
                          ]),
                          builder: (context, _) {
                            return _DashboardBody(
                              onReload: _reportCrudService.nothingLoaded
                                  ? _reportCrudService.refresh
                                  : null,
                              // Not the new citizen's Home until it is known
                              // that there are no reports.
                              state:
                                  _reportCrudService.firstLoading &&
                                      (dashboardState ==
                                              DashboardViewState.empty ||
                                          dashboardState ==
                                              DashboardViewState.content ||
                                          dashboardState ==
                                              DashboardViewState
                                                  .permissionRequired)
                                  ? DashboardViewState.loading
                                  : dashboardState,
                              reports: _reportCrudService.reports.value,
                              displayName: profile.isGuest
                                  ? 'Guest'
                                  : profile.fullName,
                              onReset: _dashboardStateService.reset,
                              onOpenSettings:
                                  widget.locationService.openAppSettings,
                              nearbySecondingReport: _nearbySecondingReport,
                              nearYou: _nearYouSection(),
                              secondingBusy: _secondingBusy,
                              onConfirmNearby: _confirmNearbySeconding,
                              onDismissNearby: _dismissNearbySeconding,
                              onCreateReport: () => Navigator.of(
                                context,
                              ).push(citizenCreateReportTabRoute(context)),
                              onViewReports: () => Navigator.of(
                                context,
                              ).push(citizenReportsTabRoute(context)),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ),
            const Align(
              alignment: Alignment.topCenter,
              child: CivicTopBar(showNotifications: false, isHomeTab: true),
            ),
            if (!keyboardVisible)
              Align(alignment: Alignment.bottomCenter, child: nav),
          ],
        ),
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({
    required this.state,
    required this.onReload,
    required this.reports,
    required this.displayName,
    required this.onReset,
    required this.onOpenSettings,
    required this.onCreateReport,
    required this.onViewReports,
    required this.nearbySecondingReport,
    this.nearYou,
    required this.secondingBusy,
    required this.onConfirmNearby,
    required this.onDismissNearby,
  });

  final Widget? nearYou;
  final DashboardViewState state;

  /// Set when the reports never came, so Home must not say there are none.
  final Future<void> Function()? onReload;
  final List<CivicReport> reports;
  final String displayName;
  final VoidCallback onReset;
  final VoidCallback onOpenSettings;
  final VoidCallback onCreateReport;
  final VoidCallback onViewReports;
  final NearbySecondingReport? nearbySecondingReport;
  final bool secondingBusy;
  final VoidCallback onConfirmNearby;
  final VoidCallback onDismissNearby;

  @override
  Widget build(BuildContext context) {
    final reportState = switch (state) {
      DashboardViewState.content || DashboardViewState.empty =>
        reports.isEmpty ? DashboardViewState.empty : DashboardViewState.content,
      // Citizens with reports see the location state inside Near you, so
      // Home stays usable rather than giving way to the permission panel.
      DashboardViewState.permissionRequired
          when reports.isNotEmpty && nearYou != null =>
        DashboardViewState.content,
      _ => state,
    };

    return AnimatedSwitcher(
      duration: AppMotion.duration(context, AppMotionDuration.standard),
      child: switch (reportState) {
        DashboardViewState.loading => const _DashboardLoading(),
        DashboardViewState.content => _DashboardContent(
          reports: reports,
          displayName: displayName,
          onViewReports: onViewReports,
          nearYou: nearYou,
          nearbySecondingReport: nearbySecondingReport,
          secondingBusy: secondingBusy,
          onConfirmNearby: onConfirmNearby,
          onDismissNearby: onDismissNearby,
        ),
        DashboardViewState.empty when onReload != null => ListView(
          key: const ValueKey('dashboard-load-failed'),
          padding:
              civicContentPadding(context) +
              const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
          children: [
            LoadFailedMessage(
              title: 'Reports could not load',
              message: 'Try again. No data was changed.',
              onRetry: onReload,
            ),
          ],
        ),
        DashboardViewState.empty => _DashboardEmptyContent(
          displayName: displayName,
          onCreateReport: onCreateReport,
          nearbySecondingReport: nearbySecondingReport,
          secondingBusy: secondingBusy,
          onConfirmNearby: onConfirmNearby,
          onDismissNearby: onDismissNearby,
        ),
        DashboardViewState.success => _DashboardStatePanel(
          icon: AppIcons.success,
          title: 'Report submitted',
          message:
              'Your report was received and routed to the responsible civic team.',
          actionLabel: 'View My Reports',
          onAction: onViewReports,
        ),
        DashboardViewState.error => _DashboardStatePanel(
          icon: AppIcons.error,
          title: 'Reports could not load',
          message: 'Try again. No data was changed.',
          actionLabel: 'Try Again',
          onAction: onReset,
        ),
        DashboardViewState.offline => _DashboardStatePanel(
          icon: AppIcons.offline,
          title: 'You are offline',
          message: 'Saved dashboard content is shown until connection returns.',
          actionLabel: 'Show Saved Content',
          onAction: onReset,
        ),
        DashboardViewState.permissionRequired => _DashboardStatePanel(
          icon: AppIcons.permissionDenied,
          title: 'Permission required',
          message: 'Enable location permission to view nearby civic issues.',
          actionLabel: 'Open Settings',
          onAction: onOpenSettings,
        ),
        DashboardViewState.disabled => _DashboardContent(
          reports: <CivicReport>[],
          displayName: displayName,
          actionsDisabled: true,
          onViewReports: null,
          nearbySecondingReport: null,
          secondingBusy: false,
          onConfirmNearby: onConfirmNearby,
          onDismissNearby: onDismissNearby,
        ),
      },
    );
  }
}

/// Phone order: hero, standing, the rest. Wide: hero and the rest on the
/// left (2), standing on the right (1).
List<Widget> _homeSections({
  required bool wide,
  required List<Widget> hero,
  required List<Widget> side,
  required List<Widget> rest,
}) {
  if (!wide) return [...hero, ...side, ...rest];
  return [
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [...hero, ...rest],
          ),
        ),
        const SizedBox(width: AppSpacing.xl),
        Expanded(
          child: Column(
            key: const ValueKey('citizen-home-side-column'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: side,
          ),
        ),
      ],
    ),
  ];
}

/// Width of the Home content area at which the side column appears.
@visibleForTesting
const double citizenHomeSplitWidth = 880;

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.reports,
    required this.displayName,
    required this.onViewReports,
    this.actionsDisabled = false,
    this.nearYou,
    required this.nearbySecondingReport,
    required this.secondingBusy,
    required this.onConfirmNearby,
    required this.onDismissNearby,
  });

  final List<CivicReport> reports;
  final String displayName;
  final VoidCallback? onViewReports;
  final bool actionsDisabled;

  /// Citizens with reports see Near you where new citizens see the big
  /// "Report a Community Issue" card; it also carries the nearby reports, so
  /// the single confirm card stays away.
  final Widget? nearYou;
  final NearbySecondingReport? nearbySecondingReport;
  final bool secondingBusy;
  final VoidCallback onConfirmNearby;
  final VoidCallback onDismissNearby;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 360;
        final horizontalPadding = compact ? AppSpacing.sm : AppSpacing.md;
        // Desktop: standing (or the guest notice) moves into a side column
        // next to the greeting, 2:1, as in the Figma Citizen Home desktop
        // frame and web. Measured on this screen's own width, so it starts
        // at the same 880px content width as the other Flutter split screens.
        final wide = constraints.maxWidth >= citizenHomeSplitWidth;

        final hero = <Widget>[
          nearYou ??
              _ReportHeroCard(
                actionsDisabled: actionsDisabled,
                onReportNow: () => Navigator.of(
                  context,
                ).push(citizenCreateReportTabRoute(context)),
                onViewReports: onViewReports,
              ),
          const SizedBox(height: AppSpacing.xl),
          if (actionsDisabled) ...[
            const _InlineStateBanner(
              icon: AppIcons.warning,
              title: 'Actions disabled',
              message:
                  'Reporting is temporarily unavailable during maintenance.',
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
        ];
        const side = <Widget>[
          _CitizenStandingSummary(),
          _GuestDashboardNotice(),
        ];
        final rest = <Widget>[
          if (nearYou == null && nearbySecondingReport != null) ...[
            NearbySecondingCard(
              report: nearbySecondingReport!,
              busy: secondingBusy,
              onConfirm: onConfirmNearby,
              onNotSure: onDismissNearby,
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
          const _QuickActionGrid(),
          const SizedBox(height: AppSpacing.xl),
          _AnalyticsRow(reports: reports),
          const SizedBox(height: AppSpacing.xl),
          _RecentReportsSection(reports: reports, onViewReports: onViewReports),
        ];

        return ListView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            civicContentPadding(context).top + AppSpacing.lg,
            horizontalPadding,
            civicContentPadding(context).bottom + AppSpacing.lg,
          ),
          children: [
            Text(
              '${timeBasedGreeting()}, ${displayName.trim().isEmpty ? 'Citizen' : displayName.trim()}',
              style: compact
                  ? theme.textTheme.headlineMedium
                  : theme.textTheme.headlineLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              "Let's improve our community together.",
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.secondary,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            ..._homeSections(wide: wide, hero: hero, side: side, rest: rest),
          ],
        );
      },
    );
  }
}

class _CitizenStandingSummary extends StatelessWidget {
  const _CitizenStandingSummary();
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<CitizenProfile>(
    valueListenable: ProfileCrudService.instance.profile,
    builder: (context, profile, _) {
      final standing = profile.isGuest ? null : profile.trustRating;
      if (standing == null) return const SizedBox.shrink();
      final scheme = Theme.of(context).colorScheme;
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        child: Material(
          color: scheme.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.allMd,
            side: BorderSide(color: scheme.outlineVariant),
          ),
          child: TrustStanding(
            standing: standing,
            onOpenDetail: () =>
                Navigator.of(context).push(citizenProfileTabRoute(context)),
          ),
        ),
      );
    },
  );
}

/// Both empty and populated dashboards must explain the real guest session.
class _GuestDashboardNotice extends StatelessWidget {
  const _GuestDashboardNotice();
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<CitizenProfile>(
    valueListenable: ProfileCrudService.instance.profile,
    builder: (context, profile, _) => !profile.isGuest
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xl),
            child: _InlineStateBanner(
              icon: AppIcons.profile,
              title: "You're browsing as a guest",
              message:
                  'Reports are tied to this guest session. Create an account to keep access across devices.',
              actionLabel: 'Create Account',
              onAction: () => Navigator.of(context).pushNamed('/registration'),
            ),
          ),
  );
}

class _DashboardEmptyContent extends StatelessWidget {
  const _DashboardEmptyContent({
    required this.displayName,
    required this.onCreateReport,
    required this.nearbySecondingReport,
    required this.secondingBusy,
    required this.onConfirmNearby,
    required this.onDismissNearby,
  });

  final String displayName;
  final VoidCallback onCreateReport;
  final NearbySecondingReport? nearbySecondingReport;
  final bool secondingBusy;
  final VoidCallback onConfirmNearby;
  final VoidCallback onDismissNearby;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 360;
        final horizontalPadding = compact ? AppSpacing.sm : AppSpacing.md;

        return ListView(
          key: const ValueKey('dashboard-empty-content'),
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            civicContentPadding(context).top + AppSpacing.lg,
            horizontalPadding,
            civicContentPadding(context).bottom + AppSpacing.lg,
          ),
          children: [
            Text(
              '${timeBasedGreeting()}, ${displayName.trim().isEmpty ? 'Citizen' : displayName.trim()}',
              style: compact
                  ? theme.textTheme.headlineMedium
                  : theme.textTheme.headlineLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              "Let's improve our community together.",
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.secondary,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            ..._homeSections(
              wide: constraints.maxWidth >= citizenHomeSplitWidth,
              hero: [
                _ReportHeroCard(
                  actionsDisabled: false,
                  onReportNow: onCreateReport,
                  onViewReports: null,
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
              side: const [_CitizenStandingSummary(), _GuestDashboardNotice()],
              rest: [
                if (nearbySecondingReport != null) ...[
                  NearbySecondingCard(
                    report: nearbySecondingReport!,
                    busy: secondingBusy,
                    onConfirm: onConfirmNearby,
                    onNotSure: onDismissNearby,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
                const _QuickActionGrid(),
                const SizedBox(height: AppSpacing.xl),
                const _EmptyAnalyticsRow(),
                const SizedBox(height: AppSpacing.xl),
                _EmptyRecentReportsCard(onCreateReport: onCreateReport),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _ReportHeroCard extends StatelessWidget {
  const _ReportHeroCard({
    required this.actionsDisabled,
    required this.onReportNow,
    required this.onViewReports,
  });

  final bool actionsDisabled;
  final VoidCallback onReportNow;
  final VoidCallback? onViewReports;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onPrimary = theme.colorScheme.onPrimary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: const BoxDecoration(
        // Same-hue depth gradient (primary -> its own darker shade) —
        // matches the treatment on Maintenance's Weekly Completion card
        // and Ministry's bar charts, one consistent "soft hero" language
        // rather than a different gradient per screen.
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryPressed],
        ),
        borderRadius: AppComponentRadius.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Report a Community Issue',
            style: theme.textTheme.titleLarge?.copyWith(color: onPrimary),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Share an issue in your community with its location and clear photos.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: onPrimary.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: PressScale(
              child: FilledButton(
                onPressed: actionsDisabled ? null : onReportNow,
                style: FilledButton.styleFrom(
                  backgroundColor: onPrimary,
                  foregroundColor: AppColors.primary,
                  // Without these, a disabled FilledButton falls back to the
                  // global theme's default (a near-transparent dark overlay)
                  // — legible on the app's usual light backgrounds, but
                  // unreadable against this card's gold gradient.
                  disabledBackgroundColor: onPrimary.withValues(alpha: 0.3),
                  disabledForegroundColor: AppColors.primary.withValues(
                    alpha: 0.5,
                  ),
                ),
                child: const Text('Report Now'),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: PressScale(
              child: OutlinedButton(
                onPressed: actionsDisabled ? null : onViewReports,
                style:
                    OutlinedButton.styleFrom(
                      foregroundColor: onPrimary,
                      side: BorderSide(color: onPrimary.withValues(alpha: 0.6)),
                      // Same reasoning as FilledButton above — the global theme's
                      // disabledForegroundColor is a dark slate, invisible on
                      // this card's blue gradient.
                      disabledForegroundColor: onPrimary.withValues(
                        alpha: 0.45,
                      ),
                    ).copyWith(
                      side: WidgetStateProperty.resolveWith(
                        (states) => BorderSide(
                          color: onPrimary.withValues(
                            alpha: states.contains(WidgetState.disabled)
                                ? 0.25
                                : 0.6,
                          ),
                        ),
                      ),
                    ),
                child: const Text('View My Reports'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionGrid extends StatelessWidget {
  const _QuickActionGrid();

  static const _actions = [
    (AppIcons.add, 'Report Issue', 'Submit a new report'),
    (AppIcons.report, 'My Reports', 'View report history'),
    (AppIcons.pinned, 'Nearby Reports', 'Check nearby issues'),
    (AppIcons.notificationsActive, 'Alerts', 'View notifications'),
  ];

  void _handleAction(BuildContext context, int index) {
    switch (index) {
      case 0:
        Navigator.of(context).push(citizenCreateReportTabRoute(context));
      case 1:
        Navigator.of(context).push(citizenReportsTabRoute(context));
      case 2:
        _showNearbyIssues(context);
      case 3:
        Navigator.of(context).push(citizenAlertsTabRoute(context));
    }
  }

  void _showNearbyIssues(BuildContext context) {
    final dashboard = context
        .findAncestorWidgetOfExactType<CitizenDashboardScreen>();
    final service = NearbyReportsService(
      locationService: dashboard?.locationService ?? const LocationService(),
    );
    showCivicBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) =>
          NearbyReportsSheet(load: service.discover, confirm: service.confirm),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 340;

        return GridView.builder(
          itemCount: _actions.length,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: AppSpacing.md,
            crossAxisSpacing: AppSpacing.md,
            mainAxisExtent: compact ? 188 : 176,
          ),
          itemBuilder: (context, index) {
            final action = _actions[index];
            return _QuickActionCard(
              icon: action.$1,
              title: action.$2,
              subtitle: action.$3,
              onTap: () => _handleAction(context, index),
            );
          },
        );
      },
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      label: title,
      child: GestureDetector(
        onTap: onTap,
        child: CivicGlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: AppSemanticColors.of(context).actionText,
                size: AppIconSize.lg,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(title, style: theme.textTheme.titleSmall),
              const SizedBox(height: AppSpacing.xs),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnalyticsRow extends StatelessWidget {
  const _AnalyticsRow({required this.reports});

  final List<CivicReport> reports;

  @override
  Widget build(BuildContext context) {
    final submittedCount = reports.length;
    final reviewCount = reports
        .where(
          (report) =>
              report.status == ReportStatus.underReview ||
              report.status == ReportStatus.assigned ||
              report.status == ReportStatus.inProgress,
        )
        .length;
    final resolvedCount = reports
        .where((report) => report.status == ReportStatus.resolved)
        .length;

    // Grounded in one light card — three loose stat tiles on the canvas
    // read as scattered, not clean.
    return CivicGlassCard(
      child: Row(
        children: [
          Expanded(
            child: StatTile(
              icon: AppIcons.statusSubmitted,
              value: submittedCount.toString(),
              label: 'Submitted',
            ),
          ),
          const StatTileDivider(),
          Expanded(
            child: StatTile(
              icon: AppIcons.statusUnderReview,
              value: reviewCount.toString(),
              label: 'In Review',
            ),
          ),
          const StatTileDivider(),
          Expanded(
            child: StatTile(
              icon: AppIcons.statusResolved,
              value: resolvedCount.toString(),
              label: 'Resolved',
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyAnalyticsRow extends StatelessWidget {
  const _EmptyAnalyticsRow();

  @override
  Widget build(BuildContext context) {
    return CivicGlassCard(
      child: const Row(
        children: [
          Expanded(
            child: StatTile(
              icon: AppIcons.statusSubmitted,
              value: '0',
              label: 'Submitted',
            ),
          ),
          StatTileDivider(),
          Expanded(
            child: StatTile(
              icon: AppIcons.statusUnderReview,
              value: '0',
              label: 'In Review',
            ),
          ),
          StatTileDivider(),
          Expanded(
            child: StatTile(
              icon: AppIcons.statusResolved,
              value: '0',
              label: 'Resolved',
            ),
          ),
        ],
      ),
    );
  }
}

class _RecentReportsSection extends StatelessWidget {
  const _RecentReportsSection({
    required this.reports,
    required this.onViewReports,
  });

  final List<CivicReport> reports;
  final VoidCallback? onViewReports;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Recent Reports', style: theme.textTheme.titleLarge),
            ),
            PressScale(
              child: TextButton(
                onPressed: onViewReports,
                child: const Text('View all'),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        for (final report in reports.take(3)) ...[
          _ReportListTile(
            report: report,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: const RouteSettings(
                    name: ReportTrackingScreen.routeName,
                  ),
                  builder: (_) => ReportTrackingScreen(reportId: report.id),
                ),
              );
            },
          ),
          const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}

class _EmptyRecentReportsCard extends StatelessWidget {
  const _EmptyRecentReportsCard({required this.onCreateReport});

  final VoidCallback onCreateReport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Recent Reports', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpacing.md),
        CivicGlassCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: AppIconSize.xl,
                height: AppIconSize.xl,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: AppRadius.allLg,
                ),
                child: Icon(
                  AppIcons.empty,
                  color: AppSemanticColors.of(context).actionText,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('No reports yet', style: theme.textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Your first report will appear here after submission.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: PressScale(
                        child: FilledButton(
                          onPressed: onCreateReport,
                          child: const Text('Report Now'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ReportListTile extends StatelessWidget {
  const _ReportListTile({required this.report, this.onTap});

  final CivicReport report;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 330;

        return Semantics(
          button: onTap != null,
          label: 'Track ${report.title}',
          child: GestureDetector(
            onTap: onTap,
            child: CivicGlassCard(
              child: compact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ReportTileMainContent(report: report),
                        const SizedBox(height: AppSpacing.md),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: ReportStatusBadge(status: report.status),
                        ),
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: _ReportTileMainContent(report: report)),
                        const SizedBox(width: AppSpacing.sm),
                        ReportStatusBadge(status: report.status),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _ReportTileMainContent extends StatelessWidget {
  const _ReportTileMainContent({required this.report});

  final CivicReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Icon(
          AppIcons.report,
          size: AppIconSize.md,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                report.title,
                style: theme.textTheme.titleSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                '${report.location} - ${report.timeLabel}',
                style: theme.textTheme.labelSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InlineStateBanner extends StatelessWidget {
  const _InlineStateBanner({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CivicGlassCard(
      backgroundColor: AppColors.warning.withValues(alpha: 0.1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.warning),
          const SizedBox(width: AppSpacing.md),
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
                      child: TextButton(
                        onPressed: onAction,
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        child: Text(actionLabel!),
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

class _DashboardStatePanel extends StatelessWidget {
  const _DashboardStatePanel({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: ValueKey(title),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        civicContentPadding(context).top + AppSpacing.md,
        AppSpacing.md,
        civicContentPadding(context).bottom + AppSpacing.md,
      ),
      children: [
        const SizedBox(height: AppSpacing.xxl),
        CivicStatusPanel(
          icon: icon,
          title: title,
          message: message,
          actionLabel: actionLabel,
          onAction: onAction,
        ),
      ],
    );
  }
}

class _DashboardLoading extends StatelessWidget {
  const _DashboardLoading();

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('dashboard-loading'),
      padding: civicContentPadding(context),
      child: const GhanaLoadingIndicator(label: 'Loading dashboard…'),
    );
  }
}
