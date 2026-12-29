import 'package:civic_voice/core/widgets/press_scale.dart';
import 'services/service_reach.dart';
import 'services/startup_connection.dart';
import 'services/maintenance_status_service.dart';
import 'widgets/role_sidebar.dart';
import 'widgets/launch_reveal.dart';
import 'widgets/startup_unreachable_view.dart';
import 'widgets/offline_session_banner.dart';
import 'widgets/maintenance_gate.dart';
import 'services/auth_failure_message.dart';
import 'features/admin/screens/admin_overview_screen.dart';
import 'features/admin/screens/admin_alerts_screen.dart';
import 'features/admin/screens/admin_report_routing_screen.dart';
import 'services/notification_push_registration.dart';
import 'models/notification_inbox.dart';
import 'services/notification_inbox_directory.dart';
import 'services/notification_open.dart';
import 'dart:async';
import 'dart:io' show HandshakeException, HttpOverrides, SocketException;

import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'core/widgets/steady_keyboard.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import 'core/navigation/tab_route.dart';
import 'core/theme/app_scroll_behavior.dart';
import 'core/theme/app_system_bars.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/admin/models/admin_user_management_data.dart';
import 'features/admin/models/admin_role_management_data.dart';
import 'features/admin/models/admin_profile_data.dart';
import 'features/admin/models/admin_maintenance_team_data.dart';
import 'features/admin/screens/admin_create_user_screen.dart';
import 'features/admin/screens/admin_dashboard_screen.dart';
import 'features/admin/screens/admin_maintenance_teams_screen.dart';
import 'features/admin/screens/admin_help_desk_screen.dart';
import 'features/help/screens/help_screen.dart';
import 'features/admin/screens/admin_profile_screen.dart' as admin;
import 'features/admin/screens/admin_role_management_screen.dart';
import 'features/admin/screens/admin_system_activity_screen.dart';
import 'features/admin/screens/admin_activity_detail_screen.dart';
import 'features/admin/services/admin_activity_repository.dart';
import 'features/admin/screens/admin_notifications_screen.dart';
import 'features/admin/screens/admin_system_settings_screen.dart';
import 'features/admin/screens/admin_user_details_screen.dart';
import 'features/admin/screens/admin_user_management_screen.dart';
import 'features/admin/services/admin_maintenance_team_directory.dart';
import 'features/admin/services/admin_session.dart';
import 'features/admin/services/admin_user_directory.dart';
import 'features/admin/services/admin_system_activity_directory.dart';
import 'features/authentication/screens/about_screen.dart';
import 'features/authentication/screens/change_password_screen.dart';
import 'features/authentication/screens/bio_lock_screen.dart';
import 'features/authentication/screens/forgot_password_screen.dart';
import 'features/authentication/screens/login_screen.dart';
import 'features/authentication/screens/otp_verification_screen.dart';
import 'features/authentication/screens/registration_screen.dart';
import 'features/authentication/screens/set_new_password_screen.dart';
import 'features/authentication/screens/test_role_selector_screen.dart';
import 'features/authentication/screens/welcome_screen.dart';
import 'features/citizen/screens/citizen_alerts_screen.dart';
import 'features/citizen/screens/citizen_dashboard_screen.dart';
import 'features/citizen/screens/citizen_profile_screen.dart';
import 'features/citizen/screens/citizen_reports_screen.dart';
import 'features/citizen/screens/create_report_screen.dart';
import 'features/citizen/screens/report_submitted_screen.dart';
import 'features/citizen/screens/report_tracking_screen.dart';
import 'features/citizen/services/profile_crud_service.dart';
import 'features/citizen/services/notification_permission_service.dart';
import 'features/ministry/screens/ministry_analytics_screen.dart';
import 'features/ministry/screens/ministry_dashboard_screen.dart';
import 'features/ministry/screens/ministry_municipal_performance_screen.dart';
import 'features/ministry/screens/ministry_municipality_detail_screen.dart';
import 'features/ministry/screens/ministry_profile_screen.dart' as ministry;
import 'features/ministry/screens/ministry_notifications_screen.dart';
import 'features/ministry/screens/ministry_report_insights_screen.dart';
import 'features/ministry/screens/ministry_reports_screen.dart';
import 'features/ministry/services/ministry_data_directory.dart';
import 'features/ministry/services/ministry_session.dart';
import 'features/ministry/widgets/ministry_scaffold.dart';
import 'features/ministry/widgets/ministry_tab_page.dart';
import 'features/maintenance/screens/assigned_tasks_screen.dart'
    as maintenance_tasks;
import 'features/maintenance/screens/dashboard_screen.dart'
    as maintenance_dashboard;
import 'features/maintenance/screens/maintenance_notifications_screen.dart';
import 'features/maintenance/screens/team_screen.dart' as maintenance_team;
import 'features/maintenance/screens/profile_screen.dart'
    as maintenance_profile;
import 'features/maintenance/screens/task_completed_screen.dart'
    as maintenance_completed;
import 'features/maintenance/screens/task_details_screen.dart'
    as maintenance_details;
import 'features/maintenance/screens/update_progress_screen.dart'
    as maintenance_progress;
import 'features/maintenance/services/maintenance_task_directory.dart';
import 'features/maintenance/services/maintenance_session.dart';
import 'features/maintenance/widgets/maintenance_task_access.dart';
import 'features/municipal/models/incoming_report.dart';
import 'features/municipal/models/dashboard_data.dart';
import 'features/municipal/models/resolved_report.dart';
import 'features/municipal/services/municipal_report_directory.dart';
import 'features/municipal/services/municipal_session.dart';
import 'features/municipal/screens/municipal_active_reports_screen.dart';
import 'features/municipal/screens/municipal_assign_team_screen.dart';
import 'features/municipal/screens/municipal_dashboard_screen.dart';
import 'features/municipal/screens/municipal_inbox_screen.dart';
import 'features/municipal/screens/municipal_profile_screen.dart' as municipal;
import 'features/municipal/screens/municipal_report_progress_screen.dart';
import 'features/municipal/screens/municipal_report_review_screen.dart';
import 'features/municipal/screens/municipal_resolution_details_screen.dart';
import 'features/municipal/screens/municipal_notifications_screen.dart';
import 'features/municipal/screens/municipal_resolved_reports_screen.dart';
import 'features/municipal/screens/municipal_verification_screen.dart';
import 'firebase_options.dart';
import 'models/app_role.dart';
import 'models/report_status.dart';
import 'models/assembly.dart';
import 'models/ghana_assemblies_data.dart';
import 'models/region.dart';
import 'services/api_client.dart';
import 'services/app_check_service.dart';
import 'services/password_session_service.dart';
import 'services/password_change_session.dart';
import 'services/auth_transitions.dart';
import 'services/session_scope.dart';
import 'services/app_cache_service.dart';
import 'features/citizen/models/report_draft.dart';
import 'services/idle_session_timer.dart';
import 'services/mock_auth_service.dart';
import 'services/record_freshness.dart';
import 'services/live_records.dart';
import 'services/live_updates.dart';
import 'services/screen_hold.dart';
import 'services/session_actions.dart';
import 'services/session_data_service.dart';
import 'services/notification_directory.dart';
import 'widgets/glass_dialog_backdrop.dart';
import 'widgets/in_app_notification_banner.dart';
import 'widgets/app_update_gate.dart';
import 'widgets/announcement_banner.dart';
import 'widgets/app_message.dart';

/// The store page to update from, when this platform has one.
Uri? _appStoreUrl;

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = ConnectTimeoutOverrides();
  ServiceReach.isOnline = phoneIsOnline;
  // The bundled Inter font's SIL OFL notice, shown on the licenses page.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Inter',
    ], await rootBundle.loadString(AppAssets.interLicense));
    yield LicenseEntryWithLineBreaks(const [
      'Lucide',
    ], await rootBundle.loadString(AppAssets.lucideLicense));
  });
  // The DEV app takes its Firebase project from its own google-services.json.
  await Firebase.initializeApp(
    options: appFlavor == 'dev' ? null : DefaultFirebaseOptions.currentPlatform,
  );
  await AppCheckService.activate();
  ApiClient.appCheckToken = AppCheckService.limitedUseToken;
  try {
    final info = await PackageInfo.fromPlatform();
    ApiClient.appVersion = info.version;
    _appStoreUrl = AppUpdateGate.storeUrlFor(info.packageName);
  } catch (_) {
    // Without a version the API never asks this app to update.
  }
  unawaited(MaintenanceStatusService.instance.refresh());
  await ThemeController.loadSavedTheme();
  final cachedAccountId = FirebaseAuth.instance.currentUser?.uid;
  await AppCacheService.instance.initialize(accountId: cachedAccountId);
  await MockAuthService().initialize();
  await NotificationDirectory.instance.initialize(accountId: cachedAccountId);
  if (MockAuthService().getCurrentRole() != null &&
      !AppCacheService.instance.onboardingComplete) {
    await AppCacheService.instance.markOnboardingComplete();
  }
  binding.deferFirstFrame();
  runApp(
    CivicVoiceApp.startup(
      releaseLaunchFrame: binding.allowFirstFrame,
      firstFrame: binding.waitUntilFirstFrameRasterized,
    ),
  );
}

bool _pushListenersConfigured = false;
({RemoteMessage message, String owner})? _pendingOpenedPush;

/// Global by design, not scoped to [_CivicVoiceAppState] — there is only
/// ever one [CivicVoiceApp] in the whole process, and top-level code that
/// lives outside any screen's widget tree (the `onMessage` push handler
/// below, which can fire while any screen is on top) needs a [BuildContext]
/// of its own to show an in-app banner or navigate.
final _navigatorKey = GlobalKey<NavigatorState>();
final _pushRoutes = _PushRouteObserver();

class _PushRouteObserver extends NavigatorObserver {
  Route<dynamic>? _lockRoute;
  bool get locked => _lockRoute?.isActive ?? false;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    if (topRoute.settings.name == AppRoutes.biometricLock) {
      _lockRoute = topRoute;
      InAppNotificationBanner.dismiss();
    } else if (!locked) {
      _lockRoute = null;
    }
    if (!locked && _pendingOpenedPush != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _deliverPendingPushTap();
      });
    }
  }
}

final _freshness = RecordFreshness(
  role: () => Firebase.apps.isEmpty || FirebaseAuth.instance.currentUser == null
      ? null
      : MockAuthService().getCurrentRole(),
);

/// Opening a page checks for changes made by someone else.
class _FreshnessRouteObserver extends NavigatorObserver {
  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    if (topRoute is! PageRoute || previousTopRoute == null) return;
    // After the page has built, so it never changes mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!topRoute.isCurrent) return;
      unawaited(_freshness.check());
      unawaited(
        MaintenanceStatusService.instance.refreshIfOlder(
          const Duration(minutes: 1),
        ),
      );
    });
  }
}

/// Whether System Settings is the open screen.
final _settingsOpen = ValueNotifier(false);

class _SettingsRouteObserver extends NavigatorObserver {
  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    if (topRoute is! PageRoute) return;
    final open = topRoute.settings.name == AppRoutes.adminSystemSettings;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (topRoute.isActive) _settingsOpen.value = open;
    });
  }
}

class _CitizenDraftRouteObserver extends NavigatorObserver {
  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    final name = topRoute.settings.name;
    if (topRoute is! PageRoute ||
        name == null ||
        name == AppRoutes.biometricLock ||
        MockAuthService().getCurrentRole() != AppRole.citizen) {
      return;
    }
    // Create Report is one page and saves its own step.
    if (name == AppRoutes.citizenCreateReport) return;
    final step = name == AppRoutes.citizenReviewReport
        ? ReportDraftStep.review
        : null;
    // The initial dashboard is built before the saved step is opened. Later
    // navigation to the dashboard or another screen ends the active flow.
    if (step == null && previousTopRoute == null) return;
    unawaited(AppCacheService.instance.setActiveReportStep(step));
  }
}

void _resumeCitizenDraft(NavigatorState navigator, ReportDraftStep? step) {
  if (step == null ||
      MockAuthService().getCurrentRole() != AppRole.citizen ||
      _pendingOpenedPush != null) {
    return;
  }
  navigator.push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: AppRoutes.citizenCreateReport),
      builder: (_) => CreateReportScreen(resumeAt: step),
    ),
  );
}

Future<void> _configurePushNotifications() async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return;
  unawaited(NotificationInboxDirectory.instance.refresh(reset: true));
  try {
    final messaging = FirebaseMessaging.instance;
    if (!_pushListenersConfigured) {
      _pushListenersConfigured = true;
      FirebaseMessaging.onMessage.listen((message) async {
        // An announcement arriving while the app is open shows its banner
        // straight away rather than at the next status read.
        if (message.data['type'] == 'ANNOUNCEMENT') {
          unawaited(MaintenanceStatusService.instance.refresh());
        }
        final owner = currentInboxOwner()?.key;
        if (owner == null) return;
        unawaited(_freshness.check(force: true));
        await NotificationInboxDirectory.instance.refresh(reset: true);
        if (currentInboxOwner()?.key != owner) return;
        final verified = _verifiedPushRow(message);
        // Never display private text supplied by an old account's push payload.
        if (verified != null) _showInAppBannerFor(verified, owner);
      });
      FirebaseMessaging.onMessageOpenedApp.listen(_handleOpenedPush);
      messaging.onTokenRefresh.listen((token) async {
        await _pushRegistration.bind(token);
      });
      unawaited(_readInitialPush(messaging));
    }
    final owner = currentInboxOwner()?.key;
    final token = await messaging.getToken();
    if (token != null && owner != null && currentInboxOwner()?.key == owner) {
      await _pushRegistration.bind(token);
    }
  } catch (_) {
    // Notifications never block sign-in or application startup.
  }
}

Future<void> _readInitialPush(FirebaseMessaging messaging) async {
  final owner = currentInboxOwner()?.key;
  try {
    final message = await messaging.getInitialMessage();
    if (message != null && owner != null && currentInboxOwner()?.key == owner) {
      _handleOpenedPush(message);
    }
  } catch (_) {
    // An unavailable launch notification does not affect startup.
  }
}

String get _pushPlatform => defaultTargetPlatform.name.toLowerCase();

final _pushRegistration = NotificationPushRegistration(
  owner: () => currentInboxOwner()?.key,
  credential: () async => FirebaseAuth.instance.currentUser?.getIdToken(),
  register: (auth, token) => ApiClient.instance.registerPushToken(
    idToken: auth,
    token: token,
    platform: _pushPlatform,
  ),
  unregister: (auth, token) =>
      ApiClient.instance.unregisterPushToken(idToken: auth, token: token),
);

InboxNotification? _verifiedPushRow(RemoteMessage message) {
  final rows = NotificationInboxDirectory.instance.page?.rows;
  final id = message.data['notificationId'];
  if (rows == null || !inboxId(id)) return null;
  for (final row in rows) {
    if (row.id == id) return row;
  }
  return null;
}

void _handleOpenedPush(RemoteMessage message) {
  // Opening an announcement's notification shows its banner in the app too.
  unawaited(MaintenanceStatusService.instance.refresh());
  final owner = currentInboxOwner();
  if (owner == null || !_canOpenPush(message, owner.key)) return;
  unawaited(_openWorkflowPush(message, owner));
}

bool _canOpenPush(RemoteMessage message, String owner) {
  if (currentInboxOwner()?.key != owner) return false;
  if (_navigatorKey.currentState == null || _pushRoutes.locked) {
    _pendingOpenedPush = (message: message, owner: owner);
    return false;
  }
  return true;
}

Future<void> _openWorkflowPush(RemoteMessage message, InboxOwner owner) =>
    _openNotification(
      message.data['notificationId'],
      owner.role,
      () => _canOpenPush(message, owner.key),
    );

Future<void> _openNotification(
  Object? id,
  AppRole role,
  bool Function() canOpen,
) => openNotification(
  inbox: NotificationInboxDirectory.instance,
  id: id,
  role: role,
  fallback: _notificationsRouteForRole(role),
  canOpen: canOpen,
  push: (route, arguments) {
    final navigator = _navigatorKey.currentState;
    if (navigator != null) showOpened(navigator, route, arguments);
  },
);

void _deliverPendingPushTap() {
  final pending = _pendingOpenedPush;
  _pendingOpenedPush = null;
  if (pending != null && currentInboxOwner()?.key == pending.owner) {
    _handleOpenedPush(pending.message);
  }
}

/// Foreground content comes only from the current owner's verified server page.
void _showInAppBannerFor(InboxNotification item, String owner) {
  final overlay = _navigatorKey.currentState?.overlay;
  if (overlay == null ||
      _pushRoutes.locked ||
      currentInboxOwner()?.key != owner) {
    return;
  }
  InAppNotificationBanner.show(
    overlay,
    title: item.title,
    message: item.body,
    icon: AppIcons.notifications,
    color: AppColors.primary,
    onTap: () {
      final current = currentInboxOwner();
      if (_pushRoutes.locked || current?.key != owner) return;
      unawaited(
        _openNotification(
          item.id,
          current!.role,
          () => !_pushRoutes.locked && currentInboxOwner()?.key == owner,
        ),
      );
    },
  );
}

String? _notificationsRouteForRole(AppRole? role) => switch (role) {
  AppRole.citizen => AppRoutes.citizenAlerts,
  AppRole.municipalOfficer => AppRoutes.municipalNotifications,
  AppRole.maintenanceTeam => AppRoutes.maintenanceNotifications,
  AppRole.ministrySupervisor => AppRoutes.ministryNotifications,
  AppRole.systemAdministrator => AppRoutes.adminNotifications,
  null => null,
};

bool _notificationPromptShowing = false;
Future<void> _offerNotificationPermissionAfterLogin(
  BuildContext context,
) async {
  final owner = currentInboxOwner()?.key;
  if (owner == null || _notificationPromptShowing || !context.mounted) return;
  _notificationPromptShowing = true;
  final service = const NotificationPermissionService();
  try {
    final status = await service.currentStatus();
    if (owner != currentInboxOwner()?.key || !context.mounted) return;
    if (status.isGranted) {
      await service.markAsked();
      return;
    }
    if (await service.hasAskedBefore()) return;
    if (owner != currentInboxOwner()?.key || !context.mounted) return;
    final blocked = status.isPermanentlyDenied || status.isRestricted;
    final allow = await showDialog<bool>(
      context: context,
      animationStyle: AppMotion.dialogAnimation(context),
      barrierDismissible: false,
      builder: (context) => GlassDialogBackdrop(
        child: AlertDialog(
          icon: Icon(
            AppIcons.notifications,
            color: AppSemanticColors.of(context).actionText,
          ),
          title: Text(blocked ? 'Notifications Are Blocked' : 'Stay Updated'),
          content: Text(
            blocked
                ? 'Allow notifications in app settings to get updates when CivicVoice is closed. Your inbox still works.'
                : 'Allow notifications so CivicVoice can alert you about report updates and tasks even when the app is closed.',
          ),
          actions: [
            PressScale(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Not Now'),
              ),
            ),
            PressScale(
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(blocked ? 'Open Settings' : 'Allow'),
              ),
            ),
          ],
        ),
      ),
    );
    if (owner != currentInboxOwner()?.key || !context.mounted) return;
    if (allow == true) {
      if (blocked) {
        await service.markAsked();
        await service.openSettings();
      } else {
        await service.requestOnce();
      }
      if (owner == currentInboxOwner()?.key) {
        await _configurePushNotifications();
      }
    } else {
      await service.markAsked();
    }
  } catch (_) {
    // Optional OS capabilities never turn verified sign-in into a failure.
  } finally {
    _notificationPromptShowing = false;
  }
}

/// No network, a slow network or the API down, as opposed to the server
/// answering "no" or a local fault.
bool _isNetworkFailure(Object error) =>
    error is TimeoutException ||
    error is SocketException ||
    error is HandshakeException ||
    error is http.ClientException ||
    error is ApiException &&
        (error.statusCode == 0 ||
            error.statusCode == 408 ||
            error.statusCode >= 500) ||
    error is FirebaseAuthException && error.code == 'network-request-failed';

/// The server, or Firebase, says this account may not be used here.
bool _isDenied(Object error) =>
    error is ApiException && [401, 403, 404].contains(error.statusCode) ||
    error is FirebaseAuthException &&
        [
          'user-disabled',
          'user-token-expired',
          'invalid-user-token',
          'user-not-found',
        ].contains(error.code);

/// Different for every sign-in. Null while nobody is signed in, or a new
/// password has to be set first.
Object? _liveSession() {
  if (Firebase.apps.isEmpty) return null;
  final uid = FirebaseAuth.instance.currentUser?.uid;
  final auth = MockAuthService();
  if (uid == null ||
      auth.getCurrentRole() == null ||
      auth.mustChangePasswordOnFirstLogin()) {
    return null;
  }
  return (
    uid,
    AppCacheService.instance.sessionGeneration,
    auth.getCurrentRole(),
    auth.getCurrentAdminTier(),
    auth.getCurrentAssembly()?.fullName,
  );
}

/// Whether [user] still has the role and place this phone signed in with.
bool _sameAccess(SyncedUser user) {
  final auth = MockAuthService(), role = _appRoleForBackendRole(user.role);
  if (!user.active ||
      user.mustChangePassword != auth.mustChangePasswordOnFirstLogin() ||
      role != auth.getCurrentRole()) {
    return false;
  }
  return switch (role) {
    AppRole.systemAdministrator =>
      (user.adminTier != 'admin') == auth.isSuperAdmin &&
          (auth.isSuperAdmin ||
              _placeOf(user).assembly == auth.getCurrentAssembly()),
    AppRole.municipalOfficer =>
      user.publicId == MunicipalSession.instance.profile.value.employeeId &&
          _assemblyName(user) ==
              MunicipalSession.instance.profile.value.department,
    // Their team and assembly are read with their tasks.
    _ => true,
  };
}

/// Longest any single startup call (token refresh) may take.
const _startupCallTimeout = Duration(seconds: 10);

Future<void> _restorePersistedSession(bool Function() isCurrent) async {
  final transitions = AuthTransitions.instance;
  while (transitions.isBusy) {
    await transitions.settled;
  }
  if (!isCurrent()) return;
  final firebaseUser = FirebaseAuth.instance.currentUser;
  final uid = firebaseUser?.uid;
  AuthTransitionLease? transition;
  var missingIdentity = false;
  try {
    await transitions.run<void>((lease) async {
      transition = lease;
      void check() {
        if (!isCurrent() || FirebaseAuth.instance.currentUser?.uid != uid) {
          lease.cancel();
        }
        lease.check();
      }

      check();
      if (firebaseUser == null) {
        missingIdentity = true;
        return;
      }
      // A token refresh needs the network; never let it hold launch open.
      final token = await firebaseUser.getIdToken().timeout(
        _startupCallTimeout,
      );
      check();
      if (token == null) return;
      final synced = await ApiClient.instance.syncUser(idToken: token);
      check();
      final role = await _activateVerifiedSession(
        uid!,
        synced,
        transition: lease,
      );
      check();
      StartupConnection.instance.markReached();
      unawaited(SessionDataService.refreshForRole(role));
    });
    if (missingIdentity && transition?.isLatest == true && isCurrent()) {
      await endSession();
    }
  } catch (error) {
    final denied = _isDenied(error);
    if (denied &&
        transition?.isLatest == true &&
        isCurrent() &&
        FirebaseAuth.instance.currentUser?.uid == uid) {
      StartupConnection.instance.markReached();
      await endSession();
    } else if (!denied && _isNetworkFailure(error)) {
      // No network, a slow network or the API down: keep the saved session
      // and let the app say it couldn't reach CivicVoice.
      StartupConnection.instance.markUnreachable();
    }
    // A transient provider/storage failure preserves the existing offline
    // behavior; it never leaves startup waiting on an unhandled exception.
  }
}

void _primeRoleIdentity(AppRole role, SyncedUser syncedUser) {
  if (role == AppRole.citizen) {
    ProfileCrudService.instance.loadSignedInUser(syncedUser);
  } else if (role == AppRole.systemAdministrator) {
    AdminUserDirectory.instance.currentApiUserId = syncedUser.id;
    final adminSession = AdminSession.instance;
    adminSession.accountName.value = syncedUser.fullName;
    if (syncedUser.adminTier == 'admin') {
      adminSession.setDashboardIdentity(
        fullName: syncedUser.fullName,
        municipality: adminSession.assembly?.fullName ?? syncedUser.assembly,
      );
    } else {
      adminSession.clearDashboardIdentity();
    }
  }
}

Future<void> _finishPostLoginNotifications() async {
  if (Firebase.apps.isEmpty) return;
  await Future<void>.delayed(Duration.zero);
  await _configurePushNotifications();
  final context = _navigatorKey.currentContext;
  if (context != null &&
      context.mounted &&
      MockAuthService().getCurrentRole() != AppRole.citizen) {
    await _offerNotificationPermissionAfterLogin(context);
  }
}

/// Every route name in the app in one place — merges authentication's
/// original `AppRoutes` class with every citizen screen's own scattered
/// `static const routeName` statics, so there's a single registry instead
/// of two competing ones.
abstract final class AppRoutes {
  const AppRoutes._();

  // Authentication — the native splash hands off directly to onboarding.
  static const welcome = '/welcome';
  static const login = '/login';
  static const registration = '/registration';
  static const forgotPassword = '/forgot-password';
  static const biometricLock = '/biometric-lock';
  static const about = '/about';

  /// Shared across every already-authenticated role's Profile screen —
  /// see [ChangePasswordScreen]'s own doc comment for why this is a
  /// single cross-module destination rather than one per module.
  static const changePassword = '/change-password';
  static const forcePasswordReset = '/force-password-reset';
  static const testRoleSelector = '/test-role-selector';

  // Citizen.
  static const citizenDashboard = '/citizen/dashboard';
  static const citizenAlerts = '/citizen/alerts';
  static const citizenProfile = '/citizen/profile';
  static const citizenReports = '/citizen/reports';
  static const citizenCreateReport = '/citizen/create-report';
  static const citizenReportSubmitted = '/citizen/report-submitted';
  static const citizenReportTracking = '/citizen/report-tracking';
  static const citizenReviewReport = '/citizen/review-report';

  // Admin.
  static const adminDashboard = '/admin/dashboard';
  static const adminAlerts = '/admin/alerts';
  static const adminReportRouting = '/admin/report-routing';
  static const adminUserManagement = '/admin/user-management';
  static const adminUserDetails = '/admin/user-details';
  static const adminCreateUser = '/admin/create-user';
  static const adminMaintenanceTeams = '/admin/maintenance-teams';
  static const adminMaintenanceTeamDetails = '/admin/maintenance-team-details';
  static const adminMaintenanceTeamForm = '/admin/maintenance-team-form';
  static const adminRoleManagement = '/admin/role-management';
  static const adminSystemActivity = '/admin/system-activity';
  static const adminActivityDetail = AdminActivityDetailScreen.routeName;
  static const adminNotifications = '/admin/notifications';
  static const adminSystemSettings = '/admin/system-settings';
  static const adminProfile = '/admin/profile';

  // Ministry.
  static const ministryDashboard = '/ministry/dashboard';
  static const ministryReports = '/ministry/reports';
  static const ministryReportInsights = '/ministry/report-insights';
  static const ministryAnalytics = '/ministry/analytics';
  static const ministryMunicipalPerformance = '/ministry/municipal-performance';
  static const ministryMunicipalityDetail = '/ministry/municipality-detail';
  static const ministryProfile = '/ministry/profile';
  static const ministryNotifications = '/ministry/notifications';

  // Municipal.
  static const municipalDashboard = '/municipal/dashboard';
  static const municipalInbox = '/municipal/inbox';
  static const municipalActiveReports = '/municipal/active-reports';
  static const municipalReportReview = '/municipal/report-review';
  static const municipalAssignTeam = '/municipal/assign-team';
  static const municipalReportProgress = '/municipal/report-progress';
  static const municipalVerification = '/municipal/verification';
  static const municipalResolvedReports = '/municipal/resolved-reports';
  static const municipalResolutionDetails = '/municipal/resolution-details';
  static const municipalProfile = '/municipal/profile';
  static const municipalNotifications = '/municipal/notifications';

  // Maintenance.
  static const maintenanceDashboard = '/maintenance/dashboard';
  static const maintenanceAssignedTasks = '/maintenance/assigned-tasks';
  static const maintenanceTaskDetails = '/maintenance/task-details';
  static const maintenanceUpdateProgress = '/maintenance/update-progress';
  static const maintenanceTaskCompleted = '/maintenance/task-completed';
  static const maintenanceProfile = '/maintenance/profile';
  static const maintenanceTeam = '/maintenance/team';
  static const maintenanceNotifications = '/maintenance/notifications';
}

bool _firebaseHasUser() =>
    Firebase.apps.isNotEmpty && FirebaseAuth.instance.currentUser != null;

class CivicVoiceApp extends StatefulWidget {
  const CivicVoiceApp({super.key, this.initialRoute, this.passwordSessions})
    : _releaseLaunchFrame = null,
      _firstFrame = null,
      _restoreSession = _restorePersistedSession,
      _configureNotifications = _configurePushNotifications,
      _startupBudget = _defaultStartupBudget,
      _hasSignedInIdentity = _firebaseHasUser;

  const CivicVoiceApp.startup({
    super.key,
    required VoidCallback this._releaseLaunchFrame,
    this._firstFrame,
    this._restoreSession = _restorePersistedSession,
    this._configureNotifications = _configurePushNotifications,
    this._startupBudget = _defaultStartupBudget,
    this._hasSignedInIdentity = _firebaseHasUser,
  }) : initialRoute = null,
       passwordSessions = null;

  /// How long launch waits for the session check before opening on the
  /// saved session (or a "Can't reach CivicVoice" state) instead.
  static const _defaultStartupBudget = Duration(seconds: 4);

  final String? initialRoute;
  final PasswordSessionService? passwordSessions;
  final VoidCallback? _releaseLaunchFrame;

  /// When the first frame is on the screen; the opening animation waits.
  final Future<void>? _firstFrame;
  final Future<void> Function(bool Function()) _restoreSession;
  final Future<void> Function() _configureNotifications;
  final Duration _startupBudget;
  final bool Function() _hasSignedInIdentity;

  @override
  State<CivicVoiceApp> createState() => _CivicVoiceAppState();
}

class _CivicVoiceAppState extends State<CivicVoiceApp>
    with WidgetsBindingObserver {
  final _draftRoutes = _CitizenDraftRouteObserver();
  final _freshRoutes = _FreshnessRouteObserver();
  final _settingsRoutes = _SettingsRouteObserver();
  final _live = LiveRecords();
  bool _recheckingAccount = false;
  DateTime? _backgroundedAt;
  bool _biometricLockShowing = false;
  late bool _sessionRestoreComplete;

  /// Plays the opening animation once, on a real cold start only.
  late final bool _playLaunchReveal = widget._releaseLaunchFrame != null;
  VoidCallback? _releaseLaunchFrame;
  Timer? _launchFrameTimer;
  Timer? _startupBudgetTimer;

  /// Launch opened on the saved session before the check finished.
  bool _openedBeforeVerified = false;
  AppRole? _roleAtOpen;

  /// Signed in, but there's no saved session to open and CivicVoice can't
  /// be reached: show "Can't reach CivicVoice" with Retry.
  bool _startupUnreachable = false;
  bool _startupRetrying = false;
  static const _nativeSplashGrace = Duration(milliseconds: 600);
  static const _reLockThreshold = Duration(seconds: 60);

  @override
  void initState() {
    super.initState();
    _releaseLaunchFrame = widget._releaseLaunchFrame;
    _sessionRestoreComplete =
        widget.initialRoute != null ||
        (_releaseLaunchFrame == null && Firebase.apps.isEmpty);
    WidgetsBinding.instance.addObserver(this);
    if (Firebase.apps.isNotEmpty) {
      ScreenHold.instance.watch();
      LiveUpdates.instance.recheckAccount = _recheckAccount;
      _live.start();
      MockAuthService().changes.addListener(_followSession);
    }
    IdleSessionTimer.instance.onExpire = () {
      unawaited(_handleIdleTimeout());
    };
    ApiClient.onSignInAgain = () => unawaited(_handleSignInAgain());
    StartupConnection.instance.onReachable = () =>
        unawaited(_retryConnection());
    if (_sessionRestoreComplete) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _promptForNotificationPermission();
      });
    } else {
      if (_releaseLaunchFrame != null) {
        // Keep the native splash for a quick restore. Slow requests can
        // paint the quiet launch surface while verification continues.
        _launchFrameTimer = Timer(_nativeSplashGrace, _releaseNativeSplash);
      }
      _startupBudgetTimer = Timer(widget._startupBudget, _openWithoutWaiting);
      unawaited(_finishSessionRestore());
    }
  }

  void _releaseNativeSplash() {
    _launchFrameTimer?.cancel();
    final release = _releaseLaunchFrame;
    _releaseLaunchFrame = null;
    release?.call();
  }

  /// The session check is taking longer than the startup budget (slow
  /// network or the API down). Never keep the person on the launch screen:
  /// open on the saved session, or say CivicVoice can't be reached.
  void _openWithoutWaiting() {
    if (!mounted || _sessionRestoreComplete || _startupUnreachable) return;
    final role = MockAuthService().getCurrentRole();
    setState(() {
      if (role != null) {
        _openedBeforeVerified = true;
        _roleAtOpen = role;
        _sessionRestoreComplete = true;
      } else if (widget._hasSignedInIdentity()) {
        _startupUnreachable = true;
      } else {
        _sessionRestoreComplete = true;
      }
    });
    if (_sessionRestoreComplete) _runOpenHooks();
    _releaseNativeSplash();
  }

  /// What to show once a session check has finished, whenever it finishes.
  void _settleAfterRestore() {
    if (!mounted) return;
    final role = MockAuthService().getCurrentRole();
    if (_openedBeforeVerified) {
      // The app is already showing the saved session. Move only when the
      // check changed it: signed out, or a different role.
      if (role != _roleAtOpen) {
        _roleAtOpen = role;
        _navigatorKey.currentState?.pushNamedAndRemoveUntil(
          _routeForRole(role) ?? AppRoutes.login,
          (_) => false,
        );
      } else if (role != null &&
          !StartupConnection.instance.unreachable.value) {
        // Opened before the check got through; register for push now.
        unawaited(widget._configureNotifications());
      }
      return;
    }
    final cannotRoute =
        role == null &&
        widget._hasSignedInIdentity() &&
        StartupConnection.instance.unreachable.value;
    setState(() {
      _startupUnreachable = cannotRoute;
      _sessionRestoreComplete = !cannotRoute;
      if (_sessionRestoreComplete && role != null) {
        _openedBeforeVerified = true;
        _roleAtOpen = role;
      }
    });
    if (_sessionRestoreComplete) _runOpenHooks();
  }

  /// Retry from the "Can't reach CivicVoice" screen or the offline banner.
  Future<void> _retryConnection() async {
    final connection = StartupConnection.instance;
    if (connection.retrying.value) return;
    connection.retrying.value = true;
    if (mounted && _startupUnreachable) {
      setState(() => _startupRetrying = true);
    }
    try {
      await widget._restoreSession(() => mounted);
    } finally {
      connection.retrying.value = false;
      if (mounted) {
        setState(() => _startupRetrying = false);
        _settleAfterRestore();
      }
    }
  }

  /// "Sign in again" from the "Can't reach CivicVoice" screen.
  Future<void> _signInAgainFromUnreachable() async {
    await endSession();
    if (!mounted) return;
    setState(() {
      _startupUnreachable = false;
      _sessionRestoreComplete = true;
    });
    _runOpenHooks();
  }

  Future<void> _finishSessionRestore() async {
    try {
      await widget._restoreSession(() => mounted);
    } catch (_) {
      // Whatever went wrong, launch never stays on the splash: settle on
      // the saved session, Login, or "Can't reach CivicVoice".
    } finally {
      _startupBudgetTimer?.cancel();
    }
    if (mounted) _settleAfterRestore();
    _releaseNativeSplash();
  }

  bool _openHooksRan = false;

  /// Runs once, the first time the app opens past the launch screen.
  void _runOpenHooks() {
    if (_openHooksRan) return;
    _openHooksRan = true;
    _followSession();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final navigator = _navigatorKey.currentState;
      if (navigator != null && !_pushRoutes.locked) {
        _resumeCitizenDraft(
          navigator,
          AppCacheService.instance.activeReportStep,
        );
      }
      _deliverPendingPushTap();
      unawaited(_finishRestoredNotifications());
    });
  }

  /// Live updates are for whoever is signed in, once the app is open.
  void _followSession() {
    if (_sessionRestoreComplete) _live.follow(_liveSession());
  }

  /// The server said that this account changed, or refused it. Someone who is
  /// no longer allowed in is signed out; a new role or assembly opens afresh.
  Future<void> _recheckAccount() async {
    if (_recheckingAccount || AuthTransitions.instance.isBusy) return;
    _recheckingAccount = true;
    try {
      final scope = SessionScope.capture();
      SyncedUser? user;
      var denied = false;
      try {
        final token = await FirebaseAuth.instance.currentUser?.getIdToken();
        if (token == null) return;
        user = await ApiClient.instance.syncUser(idToken: token);
      } catch (error) {
        denied = _isDenied(error);
      }
      // Already signing out, for one when the answer asked for a new sign-in.
      if (!mounted || !scope.isCurrent || AuthTransitions.instance.isClosing) {
        return;
      }
      if (denied) {
        await _handleIdleTimeout();
        final context = _navigatorKey.currentContext;
        if (context != null && context.mounted) {
          showAppMessage(
            context,
            'You were signed out. Sign in again to continue.',
            tone: AppMessageTone.warning,
          );
        }
        return;
      }
      if (user == null || _sameAccess(user)) return;
      final auth = MockAuthService(), revision = auth.changes.value;
      await widget._restoreSession(() => mounted);
      final context = _navigatorKey.currentContext;
      if (context == null ||
          !context.mounted ||
          auth.changes.value == revision) {
        return;
      }
      _roleAtOpen = auth.getCurrentRole();
      _completeSignIn(context);
    } finally {
      _recheckingAccount = false;
    }
  }

  Future<void> _finishRestoredNotifications() async {
    await widget._configureNotifications();
    if (mounted) await _promptForNotificationPermission();
  }

  Future<void> _promptForNotificationPermission() async {
    // Citizen's dashboard serializes this after its location setup, including
    // restored and guest sessions. Other roles use the same shared offer.
    if (MockAuthService().getCurrentRole() == AppRole.citizen) return;
    final context = _navigatorKey.currentContext;
    if (context != null && context.mounted) {
      await _offerNotificationPermissionAfterLogin(context);
    }
  }

  @override
  void dispose() {
    _startupBudgetTimer?.cancel();
    _releaseNativeSplash();
    WidgetsBinding.instance.removeObserver(this);
    if (Firebase.apps.isNotEmpty) {
      MockAuthService().changes.removeListener(_followSession);
      LiveUpdates.instance.recheckAccount = null;
      _live.dispose();
    }
    IdleSessionTimer.instance.onExpire = null;
    IdleSessionTimer.instance.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The notification shade or a call banner leaves the app in view.
    if (state != AppLifecycleState.inactive) {
      _live.setVisible(state == AppLifecycleState.resumed);
    }
    if (state != AppLifecycleState.resumed) {
      _backgroundedAt ??= DateTime.now();
      return;
    }
    if (currentInboxOwner() != null) {
      unawaited(NotificationInboxDirectory.instance.refresh());
    }
    unawaited(_freshness.check(force: true));
    // An announcement or maintenance may have started meanwhile. The push for
    // one reaches a closed app without the app hearing of it.
    unawaited(MaintenanceStatusService.instance.refresh());
    final backgroundedAt = _backgroundedAt;
    _backgroundedAt = null;
    if (backgroundedAt == null) return;
    if (DateTime.now().difference(backgroundedAt) < _reLockThreshold) return;
    _presentBiometricLockIfDue();
  }

  void _presentBiometricLockIfDue() {
    if (_biometricLockShowing || _pushRoutes.locked) return;
    if (MockAuthService().getCurrentRole() == null) return;
    if (!AppCacheService.instance.biometricLockEnabled) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    _biometricLockShowing = true;
    navigator.push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: AppRoutes.biometricLock),
        builder: (context) => BioLockScreen(
          onAuthenticated: () {
            _biometricLockShowing = false;
            Navigator.of(context).pop();
          },
          onLogOut: () {
            _biometricLockShowing = false;
            signOut(context);
          },
        ),
      ),
    );
  }

  /// "Go to sign-in" on the maintenance page: end any session
  /// that isn't a Super Admin's and open Login.
  Future<void> _maintenanceAdminSignIn() async {
    if (MockAuthService().getCurrentRole() != null) await endSession();
    final navigator = _navigatorKey.currentState;
    if (!mounted || navigator == null) return;
    navigator.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
    // Done once Login fully covers the screen before it, so the maintenance
    // page never gives way to that one. A new page counts as open in its first
    // frame, while heroes are measured, so skip that frame.
    await WidgetsBinding.instance.endOfFrame;
    if (!navigator.mounted) return;
    Route<dynamic>? login;
    navigator.popUntil((route) {
      login = route;
      return true;
    });
    if (login case TransitionRoute(
      :final animation?,
    ) when !animation.isCompleted) {
      final shown = Completer<void>();
      void onStatus(AnimationStatus status) {
        if (!status.isAnimating && !shown.isCompleted) shown.complete();
      }

      animation.addStatusListener(onStatus);
      await shown.future.timeout(const Duration(seconds: 1), onTimeout: () {});
      animation.removeStatusListener(onStatus);
    }
  }

  /// Fires when [IdleSessionTimer] expires with no activity — real
  /// app-wide session timeout, driven by ADM-007's Session Timeout
  /// setting. A no-op if nobody's actually signed in (Welcome/onboarding,
  /// or already signed out) — there's no session to time out of.
  Future<void> _handleIdleTimeout() async {
    if (MockAuthService().getCurrentRole() == null) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return endSession();
    await signOutFrom(navigator, keepDrafts: true);
  }

  bool _signingInAgain = false;

  /// The server asked for a new sign-in while the app was in use. While a
  /// saved session is still being restored, the restore handles it itself.
  Future<void> _handleSignInAgain() async {
    if (_signingInAgain ||
        !_sessionRestoreComplete ||
        AuthTransitions.instance.isClosing ||
        MockAuthService().getCurrentRole() == null) {
      return;
    }
    _signingInAgain = true;
    try {
      await _handleIdleTimeout();
      final context = _navigatorKey.currentContext;
      if (context != null && context.mounted) {
        showAppMessage(
          context,
          'You were signed out. Sign in again to continue.',
          tone: AppMessageTone.warning,
        );
      }
    } finally {
      _signingInAgain = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.mode,
      builder: (context, themeMode, _) {
        if (!_sessionRestoreComplete) {
          return MaterialApp(
            title: 'CivicVoice',
            debugShowCheckedModeBanner: false,
            scrollBehavior: const AppScrollBehavior(),
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            builder: (context, child) => AppSystemBars(child: child!),
            home: Scaffold(
              body: _startupUnreachable
                  ? StartupUnreachableView(
                      retrying: _startupRetrying,
                      onRetry: _retryConnection,
                      onSignInAgain: _signInAgainFromUnreachable,
                    )
                  : Semantics(
                      liveRegion: true,
                      label: 'Loading CivicVoice',
                      child: Center(
                        child: Image.asset(
                          AppAssets.splashIcon,
                          width: AppSpacing.xxxxl * 2,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
            ),
          );
        }
        // A cold start with no active role isn't necessarily a fresh
        // device — it's just as often someone reopening the app after an
        // earlier sign-out/timeout. onboardingComplete is what actually
        // distinguishes "never seen this app before" (show the full
        // onboarding carousel) from "has an account, just needs to sign
        // back in" (go straight to Login).
        final signedInRoute = _routeForRole(MockAuthService().getCurrentRole());
        final effectiveInitialRoute =
            widget.initialRoute ??
            (signedInRoute != null &&
                    AppCacheService.instance.biometricLockEnabled
                ? AppRoutes.biometricLock
                : signedInRoute) ??
            (AppCacheService.instance.onboardingComplete
                ? AppRoutes.login
                : AppRoutes.welcome);

        return Listener(
          onPointerDown: (_) => IdleSessionTimer.instance.registerActivity(),
          child: MaterialApp(
            navigatorKey: _navigatorKey,
            navigatorObservers: [
              _pushRoutes,
              _draftRoutes,
              _freshRoutes,
              _settingsRoutes,
              ScreenHold.instance.observer,
            ],
            title: 'CivicVoice',
            debugShowCheckedModeBanner: false,
            scrollBehavior: const AppScrollBehavior(),
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            themeAnimationDuration: AppMotionDuration.emphasized,
            themeAnimationCurve: AppMotionCurve.emphasized,
            builder: (context, child) => AppSystemBars(
              child: LaunchReveal(
                enabled: _playLaunchReveal,
                firstFrame: widget._firstFrame,
                child: MaintenanceGate(
                  isSuperAdmin: () => MockAuthService().isSuperAdmin,
                  roleChanges: MockAuthService().changes,
                  onAdminSignIn: _maintenanceAdminSignIn,
                  onOpenSettings: () => _navigatorKey.currentState?.pushNamed(
                    AppRoutes.adminSystemSettings,
                  ),
                  settingsOpen: _settingsOpen,
                  isSignedIn: () => MockAuthService().getCurrentRole() != null,
                  isSigningIn: () => AuthTransitions.instance.active != null,
                  onReopened: () {
                    final role = MockAuthService().getCurrentRole();
                    if (role != null && Firebase.apps.isNotEmpty) {
                      unawaited(SessionDataService.refreshForRole(role));
                    }
                  },
                  child: AppUpdateGate(
                    installedVersion: ApiClient.appVersion,
                    storeUrl: _appStoreUrl,
                    child: AnnouncementBanner(
                      child: OfflineSessionBanner(
                        isSignedIn: () =>
                            MockAuthService().getCurrentRole() != null,
                        onRetry: _retryConnection,
                        child: SteadyKeyboard(
                          child: NotificationListener<ScrollNotification>(
                            onNotification: ScreenHold.instance.scrolled,
                            child: child ?? const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            initialRoute: effectiveInitialRoute,
            // NOTE: Admin/Ministry/Municipal/Maintenance routes are wired below
            // for testing via MockAuthService. Once Firebase auth is real,
            // MockAuthService and testRoleSelector will be deleted, and
            // onSignIn() will determine the user's role. The routing constants
            // and route table stay the same.
            routes: {
              // Only ever reached when onboardingComplete is still false
              // (see effectiveInitialRoute above, and _signOut/
              // _handleIdleTimeout below) — a device that's already
              // finished onboarding once never lands here again, so this
              // always starts at the first slide now.
              AppRoutes.welcome: (context) => ValueListenableBuilder<bool>(
                valueListenable:
                    MaintenanceStatusService.instance.signupsPaused,
                builder: (context, signupsPaused, _) => WelcomeScreen(
                  signupsPaused: signupsPaused,
                  onOnboardingCompleted: () => unawaited(
                    AppCacheService.instance.markOnboardingComplete(),
                  ),
                  onGetStarted: () =>
                      Navigator.of(context).pushNamed(AppRoutes.registration),
                  onContinueAsGuest: () => _continueAsGuest(context),
                  onLogin: () =>
                      Navigator.of(context).pushNamed(AppRoutes.login),
                ),
              ),
              if (kDebugMode)
                AppRoutes.testRoleSelector: (context) => TestRoleSelectorScreen(
                  // MockAuthService().selectRole(...) already ran by the time
                  // this fires (TestRoleSelectorScreen._continue awaits it
                  // first) — reusing _completeSignIn's routing means the
                  // "Simulate first login" checkbox actually gets honored here
                  // too, not just on the real LoginScreen's onSignIn.
                  onRoleSelected: (role) => _completeSignIn(context),
                  onSkip: () => Navigator.of(
                    context,
                  ).pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false),
                ),
              AppRoutes.login: (context) => _LoginRoute(
                sessions:
                    widget.passwordSessions ?? PasswordSessionService.instance,
              ),
              AppRoutes.registration: (context) => _RegistrationRoute(
                sessions:
                    widget.passwordSessions ?? PasswordSessionService.instance,
              ),
              AppRoutes.forgotPassword: (context) =>
                  const _ForgotPasswordRoute(),
              AppRoutes.biometricLock: _biometricLock,
              AppRoutes.changePassword: (context) {
                final session = PasswordChangeSession();
                return ChangePasswordScreen(
                  session: session,
                  onBack: Navigator.canPop(context)
                      ? () => Navigator.of(context).maybePop()
                      : null,
                  onSaved: () => _finishChangePassword(context, session),
                );
              },
              AppRoutes.about: (context) => AboutScreen(
                onBack: Navigator.canPop(context)
                    ? () => Navigator.of(context).maybePop()
                    : null,
              ),
              HelpScreen.routeName: (_) => const HelpScreen(),
              // Notifications open one request; the id is the argument.
              HelpRequestScreen.routeName: (context) => switch (ModalRoute.of(
                context,
              )?.settings.arguments) {
                final String id when inboxId(id) => HelpRequestScreen(id: id),
                _ => const HelpScreen(),
              },
              AdminHelpDeskScreen.routeName: (_) => const AdminHelpDeskScreen(),
              AdminHelpRequestScreen.routeName: (context) => switch (ModalRoute
                  .of(context)
                  ?.settings
                  .arguments) {
                final String id when inboxId(id) => AdminHelpRequestScreen(
                  id: id,
                ),
                _ => const AdminHelpDeskScreen(),
              },
              AppRoutes.forcePasswordReset: (context) => _forcedPasswordReset(
                context,
                widget.passwordSessions ?? PasswordSessionService.instance,
              ),
              AppRoutes.citizenDashboard: (context) => CitizenDashboardScreen(
                onLocationSetupFinished: () async {
                  if (Firebase.apps.isEmpty ||
                      FirebaseAuth.instance.currentUser == null ||
                      !context.mounted) {
                    return;
                  }
                  await _offerNotificationPermissionAfterLogin(context);
                  await _configurePushNotifications();
                },
              ),
              AppRoutes.citizenAlerts: (_) => const CitizenAlertsScreen(),
              AppRoutes.citizenProfile: (context) => CitizenProfileScreen(
                onAbout: () => Navigator.of(context).pushNamed(AppRoutes.about),
                onRegister: () =>
                    Navigator.of(context).pushNamed(AppRoutes.registration),
                onLogIn: () => Navigator.of(context).pushNamed(AppRoutes.login),
                onLogOut: () => signOut(context),
              ),
              AppRoutes.citizenReports: (_) => const CitizenReportsScreen(),
              AppRoutes.citizenCreateReport: (_) => const CreateReportScreen(),
              AppRoutes.citizenReportSubmitted: (_) =>
                  const ReportSubmittedScreen(),
              AppRoutes.citizenReportTracking: (context) =>
                  _citizenReportTracking(ModalRoute.of(context)?.settings),
              AppRoutes.adminDashboard: _adminDashboard,
              AppRoutes.adminAlerts: (_) => const AdminAlertsScreen(),
              AppRoutes.adminReportRouting: (_) =>
                  const AdminReportRoutingScreen(),
              AppRoutes.adminUserManagement: _adminUserManagement,
              AppRoutes.adminRoleManagement: _adminRoleManagement,
              AppRoutes.adminSystemActivity: _adminSystemActivity,
              AppRoutes.adminActivityDetail: (context) =>
                  AdminActivityDetailScreen.fromSettings(
                    ModalRoute.of(context)?.settings,
                  ),
              AppRoutes.adminNotifications: _adminNotifications,
              AppRoutes.adminSystemSettings: _adminSystemSettings,
              AppRoutes.adminProfile: _adminProfile,
              AppRoutes.adminUserDetails: (context) => _adminUserDetails(
                context,
                _adminUserFromSettings(ModalRoute.of(context)?.settings),
              ),
              AppRoutes.adminCreateUser: _adminCreateUser,
              AppRoutes.adminMaintenanceTeams: _adminMaintenanceTeams,
              AppRoutes.adminMaintenanceTeamForm: (context) =>
                  _adminMaintenanceTeamForm(
                    context,
                    _maintenanceTeamFromSettings(
                      ModalRoute.of(context)?.settings,
                      optional: true,
                    ),
                  ),
              AppRoutes.adminMaintenanceTeamDetails: (context) =>
                  _adminMaintenanceTeamDetails(
                    context,
                    _maintenanceTeamFromSettings(
                      ModalRoute.of(context)?.settings,
                    ),
                  ),
              AppRoutes.ministryDashboard: _ministryDashboard,
              AppRoutes.ministryReports: _ministryReports,
              AppRoutes.ministryReportInsights: _ministryReportInsights,
              AppRoutes.ministryAnalytics: _ministryAnalytics,
              AppRoutes.ministryMunicipalPerformance:
                  _ministryMunicipalPerformance,
              AppRoutes.ministryMunicipalityDetail: (context) =>
                  _ministryMunicipalityDetail(
                    context,
                    ModalRoute.of(context)?.settings,
                  ),
              AppRoutes.ministryProfile: _ministryProfile,
              AppRoutes.ministryNotifications: _ministryNotifications,
              AppRoutes.municipalDashboard: _municipalDashboard,
              AppRoutes.municipalInbox: _municipalInbox,
              AppRoutes.municipalActiveReports: _municipalActiveReports,
              AppRoutes.municipalReportReview: (context) =>
                  _municipalReportReview(
                    context,
                    _incomingReportFromSettings(
                      ModalRoute.of(context)?.settings,
                    ),
                  ),
              AppRoutes.municipalAssignTeam: (context) => _municipalAssignTeam(
                context,
                _incomingReportFromSettings(ModalRoute.of(context)?.settings),
              ),
              AppRoutes.municipalReportProgress: (context) =>
                  _municipalReportProgress(
                    context,
                    _activeReportFromSettings(ModalRoute.of(context)?.settings),
                  ),
              AppRoutes.municipalVerification: (context) =>
                  _municipalVerification(
                    context,
                    _incomingReportFromSettings(
                      ModalRoute.of(context)?.settings,
                    ),
                  ),
              AppRoutes.municipalResolvedReports: _municipalResolvedReports,
              AppRoutes.municipalResolutionDetails: (context) =>
                  _municipalResolutionDetails(
                    context,
                    _resolvedReportFromSettings(
                      ModalRoute.of(context)?.settings,
                    ),
                  ),
              AppRoutes.municipalProfile: _municipalProfile,
              AppRoutes.municipalNotifications: _municipalNotifications,
              AppRoutes.maintenanceDashboard: _maintenanceDashboard,
              AppRoutes.maintenanceAssignedTasks: _maintenanceAssignedTasks,
              AppRoutes.maintenanceTaskDetails: (context) =>
                  _maintenanceTaskDetails(
                    context,
                    _maintenanceTaskIdFromSettings(
                      ModalRoute.of(context)?.settings,
                    ),
                  ),
              AppRoutes.maintenanceUpdateProgress: (context) =>
                  _maintenanceUpdateProgress(
                    context,
                    _maintenanceTaskIdFromSettings(
                      ModalRoute.of(context)?.settings,
                    ),
                  ),
              AppRoutes.maintenanceTaskCompleted: (context) =>
                  _maintenanceTaskCompleted(
                    context,
                    _maintenanceTaskIdFromSettings(
                      ModalRoute.of(context)?.settings,
                    ),
                  ),
              AppRoutes.maintenanceProfile: _maintenanceProfile,
              AppRoutes.maintenanceTeam: _maintenanceTeam,
              AppRoutes.maintenanceNotifications: _maintenanceNotifications,
            },
            onGenerateRoute: (settings) {
              final uri = Uri.tryParse(settings.name ?? '');
              if (uri?.path == AppRoutes.adminReportRouting) {
                final reportId = uri?.queryParameters['reportId'];
                if (inboxId(reportId)) {
                  return MaterialPageRoute<void>(
                    settings: settings,
                    builder: (_) =>
                        AdminReportRoutingDetailScreen(id: reportId!),
                  );
                }
              }
              if (uri?.path == AppRoutes.adminActivityDetail) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (_) =>
                      AdminActivityDetailScreen.fromSettings(settings),
                );
              }
              if (uri?.path == AppRoutes.adminUserDetails) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) => _adminUserDetails(
                    context,
                    _adminUserFromSettings(settings),
                  ),
                );
              }
              if (uri?.path == AppRoutes.adminMaintenanceTeamForm) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) => _adminMaintenanceTeamForm(
                    context,
                    _maintenanceTeamFromSettings(settings, optional: true),
                  ),
                );
              }
              if (uri?.path == AppRoutes.adminMaintenanceTeamDetails) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) => _adminMaintenanceTeamDetails(
                    context,
                    _maintenanceTeamFromSettings(settings),
                  ),
                );
              }
              if (uri?.path == AppRoutes.ministryMunicipalityDetail) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) =>
                      _ministryMunicipalityDetail(context, settings),
                );
              }
              if (uri?.path == AppRoutes.citizenReportTracking) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) => _citizenReportTracking(settings),
                );
              }
              if (uri?.path == AppRoutes.municipalReportReview) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) => _municipalReportReview(
                    context,
                    _incomingReportFromSettings(settings),
                  ),
                );
              }
              if (uri?.path == AppRoutes.municipalVerification) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) => _municipalVerification(
                    context,
                    _incomingReportFromSettings(settings),
                  ),
                );
              }
              if (uri?.path == AppRoutes.municipalReportProgress) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) => _municipalReportProgress(
                    context,
                    _activeReportFromSettings(settings),
                  ),
                );
              }
              if (uri?.path == AppRoutes.municipalResolutionDetails) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) => _municipalResolutionDetails(
                    context,
                    _resolvedReportFromSettings(settings),
                  ),
                );
              }
              if (uri?.path == AppRoutes.municipalAssignTeam) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) => _municipalAssignTeam(
                    context,
                    _incomingReportFromSettings(settings),
                  ),
                );
              }
              if (uri?.path == AppRoutes.maintenanceTaskDetails) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) => _maintenanceTaskDetails(
                    context,
                    _maintenanceTaskIdFromSettings(settings),
                  ),
                );
              }
              if (uri?.path == AppRoutes.maintenanceUpdateProgress) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) => _maintenanceUpdateProgress(
                    context,
                    _maintenanceTaskIdFromSettings(settings),
                  ),
                );
              }
              if (uri?.path == AppRoutes.maintenanceTaskCompleted) {
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder: (context) => _maintenanceTaskCompleted(
                    context,
                    _maintenanceTaskIdFromSettings(settings),
                  ),
                );
              }
              return null;
            },
          ),
        );
      },
    );
  }
}

/// The bottom-nav tab destinations reachable via [_replaceWith] — kept as
/// its own small map (reusing the exact same builder functions the main
/// `routes:` table uses) rather than threading [tabRoute] through that
/// whole 60+ entry table, since only these are ever reached by a tab
/// switch rather than a drill-down push. Every bottom-bar tab belongs here;
/// one that is missing slides in like a page under another page.
final Map<String, WidgetBuilder> _tabRouteBuilders = {
  AppRoutes.adminDashboard: _adminDashboard,
  AppRoutes.adminMaintenanceTeams: _adminMaintenanceTeams,
  AppRoutes.adminSystemActivity: _adminSystemActivity,
  AppRoutes.adminSystemSettings: _adminSystemSettings,
  AppRoutes.adminUserManagement: _adminUserManagement,
  AppRoutes.maintenanceAssignedTasks: _maintenanceAssignedTasks,
  AppRoutes.maintenanceDashboard: _maintenanceDashboard,
  AppRoutes.maintenanceProfile: _maintenanceProfile,
  AppRoutes.maintenanceTeam: _maintenanceTeam,
  AppRoutes.ministryAnalytics: _ministryAnalytics,
  AppRoutes.ministryDashboard: _ministryDashboard,
  AppRoutes.ministryMunicipalPerformance: _ministryMunicipalPerformance,
  AppRoutes.ministryReports: _ministryReports,
  AppRoutes.municipalActiveReports: _municipalActiveReports,
  AppRoutes.municipalDashboard: _municipalDashboard,
  AppRoutes.municipalInbox: _municipalInbox,
  AppRoutes.municipalResolvedReports: _municipalResolvedReports,
};

void _replaceWith(BuildContext context, String routeName) {
  if (ModalRoute.of(context)?.settings.name == routeName) return;
  final builder = _tabRouteBuilders[routeName];
  if (builder == null) {
    // Not one of the known tab destinations — fall back to the app-wide
    // default transition rather than silently doing nothing.
    Navigator.of(context).pushReplacementNamed(routeName);
    return;
  }
  Navigator.of(
    context,
  ).pushReplacement(tabRoute(context, builder, routeName: routeName));
}

/// Maintenance Teams is a tab for an assembly Admin, and a page from the
/// drawer, with a way back, for a Super Admin.
void _openMaintenanceTeams(BuildContext context) =>
    AdminSession.instance.isSuperAdmin
    ? Navigator.of(context).pushNamed(AppRoutes.adminMaintenanceTeams)
    : _replaceWith(context, AppRoutes.adminMaintenanceTeams);

void _popOrReplaceWith(BuildContext context, String routeName) {
  final navigator = Navigator.of(context);
  if (navigator.canPop()) {
    navigator.maybePop();
    return;
  }
  _replaceWith(context, routeName);
}

/// Leaves a finished flow for the list it began from, without stacking a
/// second copy of that list on top.
void _backTo(BuildContext context, String routeName) {
  final navigator = Navigator.of(context);
  var found = false;
  navigator.popUntil((route) {
    found = route.settings.name == routeName;
    return found || route.isFirst;
  });
  if (found) return;
  navigator.pushReplacement(
    tabRoute(
      navigator.context,
      _tabRouteBuilders[routeName]!,
      routeName: routeName,
    ),
  );
}

String? _routeForRole(AppRole? role) {
  return switch (role) {
    AppRole.systemAdministrator => AppRoutes.adminDashboard,
    AppRole.ministrySupervisor => AppRoutes.ministryDashboard,
    AppRole.municipalOfficer => AppRoutes.municipalDashboard,
    AppRole.citizen => AppRoutes.citizenDashboard,
    AppRole.maintenanceTeam => AppRoutes.maintenanceDashboard,
    null => null,
  };
}

/// Maps civic_voice_api's Postgres `UserRole` string onto the Flutter
/// side's [AppRole] — the one place a real signed-in session's role gets
/// translated into the mock-era routing/session cache every other module
/// still reads via [MockAuthService].
AppRole? _appRoleForBackendRole(String role) {
  return switch (role) {
    'CITIZEN' => AppRole.citizen,
    'MUNICIPAL' => AppRole.municipalOfficer,
    'MAINTENANCE' => AppRole.maintenanceTeam,
    'MINISTRY' => AppRole.ministrySupervisor,
    'ADMIN' => AppRole.systemAdministrator,
    _ => null,
  };
}

/// The known region and assembly behind the names [user] carries.
({Region? region, Assembly? assembly}) _placeOf(SyncedUser user) {
  final region = Region.values
      .where((item) => item.name == user.region)
      .firstOrNull;
  return (
    region: region,
    assembly: ghanaAssemblies[region]
        ?.where((item) => item.name == user.assembly)
        .firstOrNull,
  );
}

String _assemblyName(SyncedUser user) =>
    _placeOf(user).assembly?.fullName ??
    user.assembly ??
    'Assembly not assigned';

Future<void> _selectSyncedRole(
  MockAuthService auth,
  AppRole role,
  SyncedUser user,
) async {
  final (:region, :assembly) = _placeOf(user);
  final tier = role == AppRole.systemAdministrator
      ? user.adminTier == 'admin'
            ? AdminTier.admin
            : AdminTier.superAdmin
      : null;
  if (role == AppRole.municipalOfficer) {
    MunicipalSession.instance.setAuthenticatedUser(
      publicId: user.publicId,
      fullName: user.fullName,
      phone: user.phone ?? 'Phone unavailable',
      region: region?.label ?? user.region ?? 'Region not assigned',
      assembly: _assemblyName(user),
    );
  }
  if (role == AppRole.maintenanceTeam) {
    MaintenanceSession.instance.setAuthenticatedUser(
      publicId: user.publicId,
      fullName: user.fullName,
      phone: user.phone ?? 'Phone unavailable',
      region: region?.label ?? user.region ?? 'Region not assigned',
      assembly: _assemblyName(user),
      teamId: user.maintenanceTeamId,
      teamName: user.maintenanceTeamName,
      teamLeadUserId: user.maintenanceTeamLeadUserId,
    );
  }
  if (role == AppRole.ministrySupervisor) {
    MinistrySession.instance.setAuthenticatedUser(
      publicId: user.publicId,
      fullName: user.fullName,
      phone: user.phone ?? 'Phone unavailable',
    );
  }
  // Hide mounted audit reads before publishing a changed verified scope.
  // The request key also fences any credential/read already in flight.
  if (auth.getCurrentRole() != role ||
      auth.getCurrentAdminTier() != tier ||
      auth.getCurrentRegion() != (tier == AdminTier.admin ? region : null) ||
      auth.getCurrentAssembly() !=
          (tier == AdminTier.admin ? assembly : null) ||
      auth.mustChangePasswordOnFirstLogin() != user.mustChangePassword) {
    AdminActivityRepository.invalidateSession();
  }
  await auth.selectRole(
    role,
    adminTier: tier,
    region: region,
    assembly: assembly,
    mustChangePasswordOnFirstLogin: user.mustChangePassword,
  );
}

/// Real Firebase + civic_voice_api sign-in, landing in the same
/// [MockAuthService] session cache every other module already reads —
/// see the NOTE above the `routes` map. Kept as a private route widget
/// (not inline in the route table) because it needs to hold its own
/// [LoginViewState] across the async round trip.
Future<AppRole> _activatePasswordSession(
  PasswordSession session, {
  AuthTransitionLease? transition,
}) =>
    _activateVerifiedSession(session.uid, session.user, transition: transition);

Future<AppRole> _activateVerifiedSession(
  String uid,
  SyncedUser user, {
  AuthTransitionLease? transition,
}) async {
  void check() {
    transition?.check();
    if (Firebase.apps.isNotEmpty &&
        FirebaseAuth.instance.currentUser?.uid != uid) {
      transition?.cancel();
      throw const AuthTransitionInterrupted();
    }
  }

  check();
  final role = _appRoleForBackendRole(user.role);
  if (role == null ||
      !user.active ||
      user.firebaseUid != uid ||
      user.id.isEmpty ||
      user.publicId.isEmpty) {
    throw const ApiException(statusCode: 403, message: 'Account unavailable.');
  }
  transition?.requireCleanupFor(uid);
  await AppCacheService.instance.activateAccount(uid);
  check();
  await NotificationDirectory.instance.activateAccount(uid);
  check();
  // Maintenance shows its page before a dashboard, not after a glimpse of
  // it. Sign-in started this read already, so there is little to wait for.
  await MaintenanceStatusService.instance
      .refreshIfOlder(const Duration(seconds: 10))
      .timeout(const Duration(seconds: 3), onTimeout: () {});
  check();
  await _selectSyncedRole(MockAuthService(), role, user);
  check();
  _primeRoleIdentity(role, user);
  return role;
}

Future<bool> _endOwnedSessionForUi(AuthTransitionLease transition) async {
  final transitions = AuthTransitions.instance;
  if (!transition.isLatest) return false;
  var revision = transitions.revision;
  if (!transition.cleanedOwned) {
    final closing = endSession();
    revision = transitions.revision;
    await closing;
  }
  return transitions.revision == revision && !transitions.isBusy;
}

LoginViewState _passwordLoginState(Object error) =>
    switch (passwordLoginFailure(error)) {
      PasswordLoginFailure.credentials => LoginViewState.invalidCredentials,
      PasswordLoginFailure.throttled => LoginViewState.rateLimited,
      PasswordLoginFailure.offline => LoginViewState.offline,
      PasswordLoginFailure.unavailable => LoginViewState.serviceUnavailable,
      PasswordLoginFailure.account => LoginViewState.accountUnavailable,
    };

class _LoginRoute extends StatefulWidget {
  const _LoginRoute({required this.sessions});
  final PasswordSessionService sessions;

  @override
  State<_LoginRoute> createState() => _LoginRouteState();
}

class _LoginRouteState extends State<_LoginRoute> {
  LoginViewState _state = LoginViewState.ready;
  AuthTransitionLease? _transition;

  @override
  void dispose() {
    _transition?.cancel();
    super.dispose();
  }

  Future<void> _handleSignIn(
    BuildContext context,
    String phone,
    String password,
    bool keepSignedIn,
  ) async {
    if (_state == LoginViewState.loading) return;
    setState(() => _state = LoginViewState.loading);
    unawaited(MaintenanceStatusService.instance.refresh());
    _transition = null;
    try {
      await AuthTransitions.instance.run<void>((transition) async {
        _transition = transition;
        void check() {
          if (!mounted) transition.cancel();
          transition.check();
        }

        final session = await widget.sessions.signIn(
          phone: phone,
          password: password,
          isCurrent: () => mounted && transition.isCurrent,
        );
        check();
        final appRole = await _activatePasswordSession(
          session,
          transition: transition,
        );
        check();
        await AppCacheService.instance.setKeepSignedIn(keepSignedIn);
        check();
        if (!context.mounted) {
          transition.cancel();
          throw const AuthTransitionInterrupted();
        }
        unawaited(SessionDataService.refreshForRole(appRole));
        _completeSignIn(context);
        unawaited(_finishPostLoginNotifications());
      }, onFailure: clearFailedAuthTransition);
    } catch (error) {
      if (!mounted || _transition?.isLatest == false) return;
      setState(() => _state = _passwordLoginState(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LoginScreen(
      state: _state,
      onBack: Navigator.canPop(context)
          ? () => Navigator.of(context).maybePop()
          : null,
      onSignIn: (phone, password, keepSignedIn) =>
          _handleSignIn(context, phone, password, keepSignedIn),
      onForgotPassword: () =>
          Navigator.of(context).pushNamed(AppRoutes.forgotPassword),
      onRegister: () =>
          Navigator.of(context).pushReplacementNamed(AppRoutes.registration),
    );
  }
}

/// Real Firebase + civic_voice_api Citizen self-registration. Form submit
/// only sends a real SMS verification code â€” the account itself isn't
/// created until that code is confirmed on [_RegistrationOtpRoute], so a
/// phone number never gets an account made against it without proving
/// ownership first.
class _RegistrationRoute extends StatefulWidget {
  const _RegistrationRoute({required this.sessions});
  final PasswordSessionService sessions;

  @override
  State<_RegistrationRoute> createState() => _RegistrationRouteState();
}

class _RegistrationRouteState extends State<_RegistrationRoute> {
  RegistrationViewState _state = RegistrationViewState.ready;
  String? _errorMessage;
  AuthFailureNotice? _codeNotice;

  Future<void> _handleCreateAccount(
    BuildContext context,
    String fullName,
    String phone,
    String password,
  ) async {
    setState(() {
      _state = RegistrationViewState.loading;
      _errorMessage = null;
      _codeNotice = null;
    });
    try {
      final expiresAt = await ApiClient.instance.sendRegistrationOtp(phone);
      if (!context.mounted) return;
      setState(() => _state = RegistrationViewState.ready);
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _RegistrationOtpRoute(
            sessions: widget.sessions,
            fullName: fullName,
            phone: phone,
            password: password,
            expiresAt: expiresAt,
          ),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _state = error.statusCode == 409
            ? RegistrationViewState.phoneAlreadyRegistered
            : RegistrationViewState.error;
        _errorMessage = error.statusCode == 409
            ? null
            : authFailureMessage(
                error,
                fallback:
                    'Could not create your account. Check your details and try again.',
              );
        _codeNotice = codeRefusal(error);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _state = RegistrationViewState.error);
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(
      MaintenanceStatusService.instance.refreshIfOlder(
        const Duration(seconds: 10),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: MaintenanceStatusService.instance.signupsPaused,
      builder: (context, paused, _) => RegistrationScreen(
        state: paused ? RegistrationViewState.paused : _state,
        errorMessage: _errorMessage,
        codeNotice: _codeNotice,
        onBack: Navigator.canPop(context)
            ? () => Navigator.of(context).maybePop()
            : null,
        onCreateAccount: (fullName, phone, password) =>
            _handleCreateAccount(context, fullName, phone, password),
        onLogin: () =>
            Navigator.of(context).pushReplacementNamed(AppRoutes.login),
      ),
    );
  }
}

/// Real OTP verification for Citizen registration — the account is only
/// created here, on a correct code, using the fullName/phone/password
/// collected on the previous screen.
class _RegistrationOtpRoute extends StatefulWidget {
  const _RegistrationOtpRoute({
    required this.sessions,
    required this.fullName,
    required this.phone,
    required this.password,
    required this.expiresAt,
  });

  final PasswordSessionService sessions;
  final String fullName;
  final String phone;
  final String password;
  final DateTime? expiresAt;

  @override
  State<_RegistrationOtpRoute> createState() => _RegistrationOtpRouteState();
}

class _RegistrationOtpRouteState extends State<_RegistrationOtpRoute> {
  bool _accountCreated = false;
  String? _ownerUid, _registeredUid;
  AuthTransitionLease? _transition;

  @override
  void initState() {
    super.initState();
    _ownerUid = FirebaseAuth.instance.currentUser?.uid;
  }

  @override
  void dispose() {
    _transition?.cancel();
    super.dispose();
  }

  bool get _originCurrent =>
      mounted &&
      (_transition?.isCurrent ?? true) &&
      FirebaseAuth.instance.currentUser?.uid == _ownerUid;
  bool get _sameHandoffIdentity {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return mounted &&
        (uid == _ownerUid || _registeredUid != null && uid == _registeredUid);
  }

  bool get _handoffCurrent =>
      _sameHandoffIdentity && (_transition?.isCurrent ?? true);
  static const _sessionChanged = ApiException(
    statusCode: 401,
    message: 'Your registration session changed. Please sign in again.',
  );

  Future<bool> _handleVerify(BuildContext context, String code) async {
    _transition = null;
    try {
      return await AuthTransitions.instance.run<bool>((transition) async {
        _transition = transition;
        if (!_originCurrent) throw _sessionChanged;
        final currentUser = FirebaseAuth.instance.currentUser;
        final guestIdToken = await currentUser?.getIdToken();
        if (!_originCurrent ||
            _ownerUid != null &&
                (guestIdToken == null || guestIdToken.isEmpty)) {
          throw _sessionChanged;
        }
        final registered = await ApiClient.instance.registerCitizen(
          fullName: widget.fullName,
          phone: widget.phone,
          password: widget.password,
          otp: code,
          guestIdToken: guestIdToken,
          expectedUid: _ownerUid,
        );
        if (!_originCurrent) throw _sessionChanged;
        _registeredUid = registered.firebaseUid;
        if (_ownerUid != null && _registeredUid != _ownerUid) {
          throw const ApiException(
            statusCode: 502,
            message:
                'Guest registration identity could not be verified. Please sign in again.',
          );
        }
        _accountCreated = true;
        final session = await widget.sessions.signIn(
          phone: widget.phone,
          password: widget.password,
          expectedUid: _registeredUid,
          isCurrent: () => _handoffCurrent,
        );
        if (!_handoffCurrent) throw _sessionChanged;
        final role = await _activatePasswordSession(
          session,
          transition: transition,
        );
        if (!_handoffCurrent) throw _sessionChanged;
        await AppCacheService.instance.setKeepSignedIn(false);
        if (!_handoffCurrent) throw _sessionChanged;
        if (!context.mounted) {
          transition.cancel();
          throw const AuthTransitionInterrupted();
        }
        unawaited(SessionDataService.refreshForRole(role));
        _completeSignIn(context);
        unawaited(_finishPostLoginNotifications());
        return true;
      }, onFailure: clearFailedAuthTransition);
    } catch (error) {
      if (!mounted) return true;
      final transition = _transition;
      if (transition == null) {
        throw const ApiException(
          statusCode: 503,
          message: 'A session change is in progress. Please wait.',
        );
      }
      if (!transition.isLatest ||
          !_sameHandoffIdentity && !transition.cleanedOwned) {
        throw _sessionChanged;
      }
      if (_accountCreated) {
        if (!await _endOwnedSessionForUi(transition)) return true;
        if (context.mounted) {
          Navigator.of(
            context,
          ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
          showAppMessage(
            context,
            'Your account was created. Sign in to continue.',
            tone: AppMessageTone.success,
          );
        }
        return true;
      }
      if (error is! ApiException) rethrow;
      if (error.statusCode == 409) {
        if (context.mounted) {
          Navigator.of(context).pop();
          showAppMessage(context, error.message, tone: AppMessageTone.error);
        }
        return true;
      }
      if (error.statusCode != 400) rethrow;
      return false;
    }
  }

  Future<DateTime?> _handleResend() {
    if (!mounted ||
        FirebaseAuth.instance.currentUser?.uid != _ownerUid ||
        _transition?.isLatest == false) {
      return Future.error(_sessionChanged);
    }
    return ApiClient.instance.sendRegistrationOtp(widget.phone);
  }

  @override
  Widget build(BuildContext context) {
    return OtpVerificationScreen(
      phoneNumber: widget.phone,
      purpose: OtpPurpose.registration,
      expiresAt: widget.expiresAt,
      onBack: () => Navigator.of(context).maybePop(),
      onVerify: (code) => _handleVerify(context, code),
      onResend: _handleResend,
    );
  }
}

void _completeSignIn(BuildContext context) {
  final auth = MockAuthService();
  final routeName = _routeForRole(auth.getCurrentRole());
  if (routeName == null) {
    Navigator.of(context).pushNamedAndRemoveUntil(
      kDebugMode ? AppRoutes.testRoleSelector : AppRoutes.login,
      (_) => false,
    );
    return;
  }
  if (auth.mustChangePasswordOnFirstLogin()) {
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.forcePasswordReset, (_) => false);
    return;
  }
  Navigator.of(context).pushNamedAndRemoveUntil(routeName, (_) => false);
}

void _startForgotPasswordOtp(
  BuildContext context,
  String phoneNumber,
  DateTime? expiresAt,
  PasswordChangeSession session,
) {
  if (!context.mounted || !session.isCurrent) return;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => OtpVerificationScreen(
        phoneNumber: phoneNumber,
        purpose: OtpPurpose.forgotPassword,
        expiresAt: expiresAt,
        onBack: () => Navigator.of(context).maybePop(),
        onResend: () async {
          session.check();
          final expiry = await ApiClient.instance.sendForgotPasswordOtp(
            phoneNumber,
          );
          session.check();
          return expiry;
        },
        onVerify: (code) async {
          late final String resetToken;
          try {
            session.check();
            resetToken = await ApiClient.instance.verifyPasswordResetOtp(
              phone: phoneNumber,
              otp: code,
            );
            session.check();
          } on ApiException catch (error) {
            if (error.statusCode == 400) return false;
            rethrow;
          }
          if (!context.mounted || !session.isCurrent) return false;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (passwordContext) => SetNewPasswordScreen(
                purpose: SetNewPasswordPurpose.forgotPassword,
                onBack: () => Navigator.of(passwordContext).maybePop(),
                onSaved: (newPassword) async {
                  final ownsCompletion = await session.savePassword(
                    phone: phoneNumber,
                    resetToken: resetToken,
                    newPassword: newPassword,
                  );
                  if (!ownsCompletion ||
                      !passwordContext.mounted ||
                      !session.isCurrent) {
                    return true;
                  }
                  Navigator.of(
                    passwordContext,
                  ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
                  return true;
                },
              ),
            ),
          );
          return true;
        },
      ),
    ),
  );
}

class _ForgotPasswordRoute extends StatefulWidget {
  const _ForgotPasswordRoute();

  @override
  State<_ForgotPasswordRoute> createState() => _ForgotPasswordRouteState();
}

class _ForgotPasswordRouteState extends State<_ForgotPasswordRoute> {
  ForgotPasswordViewState _state = ForgotPasswordViewState.ready;
  String? _errorMessage;
  AuthFailureNotice? _codeNotice;

  Future<void> _send(String phone) async {
    final session = PasswordChangeSession();
    setState(() {
      _state = ForgotPasswordViewState.loading;
      _errorMessage = null;
      _codeNotice = null;
    });
    try {
      session.check();
      final expiresAt = await ApiClient.instance.sendForgotPasswordOtp(phone);
      session.check();
      if (!mounted) return;
      _startForgotPasswordOtp(context, phone, expiresAt, session);
      setState(() => _state = ForgotPasswordViewState.ready);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _state = error.statusCode == 404
            ? ForgotPasswordViewState.phoneNotFound
            : ForgotPasswordViewState.recoveryError;
        _errorMessage = error.statusCode == 404
            ? null
            : authFailureMessage(
                error,
                fallback: 'Could not request a reset code. Please try again.',
              );
        _codeNotice = codeRefusal(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) => ForgotPasswordScreen(
    state: _state,
    errorMessage: _errorMessage,
    codeNotice: _codeNotice,
    onBack: () => Navigator.of(context).maybePop(),
    onSendCode: _send,
    onBackToLogin: () => Navigator.of(context).maybePop(),
  );
}

Widget _forcedPasswordReset(
  BuildContext context,
  PasswordSessionService sessions,
) {
  return SetNewPasswordScreen(
    purpose: SetNewPasswordPurpose.firstLogin,
    onSaved: (newPassword) async {
      AuthTransitionLease? transition;
      var passwordSaved = false;
      try {
        return await AuthTransitions.instance.run<bool>((lease) async {
          transition = lease;
          void check() {
            if (!context.mounted) lease.cancel();
            lease.check();
          }

          check();
          final user = FirebaseAuth.instance.currentUser;
          if (user == null) return false;
          final token = await user.getIdToken();
          check();
          if (token == null) return false;
          final current = await ApiClient.instance.syncUser(idToken: token);
          check();
          if (current.firebaseUid != user.uid ||
              !current.active ||
              current.isGuest ||
              !current.mustChangePassword) {
            throw const ApiException(
              statusCode: 403,
              message: 'Account verification changed. Please sign in again.',
            );
          }
          final phone = current.phone;
          if (phone == null || phone.isEmpty) return false;
          late final PasswordSession renewed;
          try {
            renewed = await sessions.completeFirstLogin(
              uid: user.uid,
              phone: phone,
              idToken: token,
              newPassword: newPassword,
              isCurrent: () =>
                  context.mounted &&
                  lease.isCurrent &&
                  FirebaseAuth.instance.currentUser?.uid == user.uid,
            );
          } on PasswordChangedSignInRequired {
            passwordSaved = true;
            lease.requireCleanupFor(user.uid, endSdkSession: true);
            rethrow;
          }
          passwordSaved = true;
          lease.requireCleanupFor(user.uid, endSdkSession: true);
          check();
          final role = await _activatePasswordSession(
            renewed,
            transition: lease,
          );
          check();
          if (!context.mounted) {
            lease.cancel();
            throw const AuthTransitionInterrupted();
          }
          unawaited(SessionDataService.refreshForRole(role));
          _completeSignIn(context);
          return true;
        }, onFailure: clearFailedAuthTransition);
      } catch (_) {
        if (!context.mounted) return true;
        final lease = transition;
        if (lease == null) return false;
        if (!lease.isLatest) return true;
        if (!passwordSaved) return false;
        if (await _endOwnedSessionForUi(lease) && context.mounted) {
          Navigator.of(
            context,
          ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
          showAppMessage(
            context,
            'Your password was changed. Sign in with the new password.',
            tone: AppMessageTone.success,
          );
        }
        return true;
      }
    },
  );
}

Widget _biometricLock(BuildContext context) {
  return BioLockScreen(
    onAuthenticated: () {
      final navigator = Navigator.of(context);
      final step = AppCacheService.instance.activeReportStep;
      navigator.pushNamedAndRemoveUntil(
        _routeForRole(MockAuthService().getCurrentRole()) ?? AppRoutes.login,
        (_) => false,
      );
      _resumeCitizenDraft(navigator, step);
    },
    onLogOut: () => signOut(context),
  );
}

/// Real Firebase Anonymous Auth session (not just "push the dashboard
/// with no session at all") — this is what lets a guest actually submit
/// and track reports via the same authenticated API every real citizen
/// uses, and what makes /citizen-register's guest-upgrade path (same
/// UID, same rows, reports carry over) possible later if they register.
Future<void> _continueAsGuest(BuildContext context) async {
  AuthTransitionLease? transition;
  try {
    await AuthTransitions.instance.run<void>((lease) async {
      transition = lease;
      void check() {
        if (!context.mounted) lease.cancel();
        lease.check();
      }

      check();
      final originalUid = FirebaseAuth.instance.currentUser?.uid;
      final credential = await FirebaseAuth.instance.signInAnonymously();
      final user = credential.user;
      if (user == null) {
        throw const ApiException(
          statusCode: 503,
          message: 'Guest session could not be verified.',
        );
      }
      if (user.uid != originalUid) lease.recordSdkUser(user.uid);
      check();
      final token = await user.getIdToken();
      check();
      if (token == null) {
        throw const ApiException(
          statusCode: 503,
          message: 'Guest session could not be verified.',
        );
      }
      final synced = await ApiClient.instance.syncUser(
        idToken: token,
        newGuest: true,
      );
      check();
      if (synced.firebaseUid != user.uid ||
          synced.role != 'CITIZEN' ||
          !synced.active) {
        throw const ApiException(
          statusCode: 403,
          message: 'Guest account could not be verified.',
        );
      }
      await _activateVerifiedSession(user.uid, synced, transition: lease);
      check();
      if (!context.mounted) {
        lease.cancel();
        throw const AuthTransitionInterrupted();
      }
      Navigator.of(context).pushNamed(
        synced.mustChangePassword
            ? AppRoutes.forcePasswordReset
            : AppRoutes.citizenDashboard,
      );
    }, onFailure: clearFailedAuthTransition);
  } catch (error) {
    if (!context.mounted || transition?.isLatest == false) return;
    showAppMessage(
      context,
      error is AuthTransitionBusy
          ? 'A session change is in progress. Please wait.'
          : error is ApiException &&
                (error.code == 'SIGNUPS_PAUSED' ||
                    error.code == 'HUMAN_CHECK_REQUIRED' ||
                    error.statusCode == 429)
          ? error.message
          : 'Could not continue as guest. Please try again.',
      tone: AppMessageTone.error,
    );
  }
}

Future<void> _finishChangePassword(
  BuildContext context,
  PasswordChangeSession session,
) async {
  if (!context.mounted || !session.isCurrent) return;
  final transitions = AuthTransitions.instance;
  final closing = endSession();
  final revision = transitions.revision;
  await closing;
  if (!context.mounted ||
      transitions.revision != revision ||
      transitions.isBusy) {
    return;
  }
  Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
}

/// Kept as a layout seam for the role dashboard builders and widget tests;
/// the former development-only floating role switch is intentionally gone.
Widget _withSwitchRoleButton(BuildContext context, Widget child) => child;

Widget _citizenReportTracking(RouteSettings? settings) {
  final argument = settings?.arguments;
  final reportId = argument is String
      ? argument
      : Uri.tryParse(settings?.name ?? '')?.queryParameters['reportId'] ?? '';

  return ReportTrackingScreen(reportId: reportId);
}

void _pushAdminUserDetails(BuildContext context, AdminUserItem user) {
  final route = Uri(
    path: AppRoutes.adminUserDetails,
    queryParameters: {'userId': user.userId},
  ).toString();
  Navigator.of(context).pushNamed(route, arguments: user);
}

AdminUserItem? _adminUserFromSettings(RouteSettings? settings) {
  final argument = settings?.arguments;
  if (argument is AdminUserItem) return argument;

  final users = AdminUserDirectory.instance.users.value;
  final uri = Uri.tryParse(settings?.name ?? '');
  final userId = uri?.queryParameters['userId'];
  if (userId != null) {
    for (final user in users) {
      if (user.userId == userId) return user;
    }
  }
  return users.isEmpty ? null : users.first;
}

void _pushMinistryMunicipalityDetail(
  BuildContext context,
  Region region,
  String name,
) => Navigator.of(context).pushNamed(
  Uri(
    path: AppRoutes.ministryMunicipalityDetail,
    queryParameters: {'region': region.name, 'name': name},
  ).toString(),
);

void _pushAdminMaintenanceTeamDetails(
  BuildContext context,
  MaintenanceTeam team,
) {
  final route = Uri(
    path: AppRoutes.adminMaintenanceTeamDetails,
    queryParameters: {'teamId': team.teamId},
  ).toString();
  Navigator.of(context).pushNamed(route, arguments: team);
}

void _pushAdminMaintenanceTeamForm(
  BuildContext context, [
  MaintenanceTeam? team,
]) {
  final route = team == null
      ? AppRoutes.adminMaintenanceTeamForm
      : Uri(
          path: AppRoutes.adminMaintenanceTeamForm,
          queryParameters: {'teamId': team.teamId},
        ).toString();
  Navigator.of(context).pushNamed(route, arguments: team);
}

MaintenanceTeam? _maintenanceTeamFromSettings(
  RouteSettings? settings, {
  bool optional = false,
}) {
  final argument = settings?.arguments;
  if (argument is MaintenanceTeam) return argument;

  final uri = Uri.tryParse(settings?.name ?? '');
  final teamId = uri?.queryParameters['teamId'];
  if (teamId != null) {
    final team = MaintenanceTeamDirectory.instance.teamById(teamId);
    if (team != null) return team;
  }
  if (optional) return null;
  final teams = MaintenanceTeamDirectory.instance.teams.value;
  return teams.isEmpty ? null : teams.first;
}

Widget _adminDashboard(BuildContext context) {
  if (Firebase.apps.isNotEmpty) {
    return AdminOverviewScreen(
      onUsers: () => _replaceWith(context, AppRoutes.adminUserManagement),
      onTeams: () => _openMaintenanceTeams(context),
      onActivity: () => _replaceWith(context, AppRoutes.adminSystemActivity),
      onAlerts: () => Navigator.of(context).pushNamed(AppRoutes.adminAlerts),
      onRoles: () =>
          Navigator.of(context).pushNamed(AppRoutes.adminRoleManagement),
      onSettings: () => _replaceWith(context, AppRoutes.adminSystemSettings),
      onProfile: () => Navigator.of(context).pushNamed(AppRoutes.adminProfile),
      onNotifications: () => _openAdminNotifications(context),
      onRouting: () =>
          Navigator.of(context).pushNamed(AppRoutes.adminReportRouting),
    );
  }
  return ValueListenableBuilder(
    valueListenable: AdminSystemActivityDirectory.instance.health,
    builder: (context, health, _) => _withSwitchRoleButton(
      context,
      AdminDashboardScreen(
        healthStats: health,
        onRefreshHealth: AdminSystemActivityDirectory.instance.refreshHealth,
        onNavigateToUsers: () =>
            _replaceWith(context, AppRoutes.adminUserManagement),
        onNavigateToRoles: () =>
            Navigator.of(context).pushNamed(AppRoutes.adminRoleManagement),
        onNavigateToSettings: () =>
            _replaceWith(context, AppRoutes.adminSystemSettings),
        onNavigateToActivity: () =>
            _replaceWith(context, AppRoutes.adminSystemActivity),
        onNavigateToMaintenanceTeams: () => _openMaintenanceTeams(context),
        onOpenProfile: () =>
            Navigator.of(context).pushNamed(AppRoutes.adminProfile),
        onNotificationsTap: () => _openAdminNotifications(context),
      ),
    ),
  );
}

Widget _adminUserManagement(
  BuildContext context, {
  AdminUserItem? initialSelectedUser,
}) {
  return AdminUserManagementScreen(
    initialSelectedUser: initialSelectedUser,
    detailsPaneBuilder: (user, onClose) =>
        _adminUserDetails(context, user, embedded: true, onClose: onClose),
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.adminDashboard),
    onNavigateToRoles: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminRoleManagement),
    onNavigateToSettings: () =>
        _replaceWith(context, AppRoutes.adminSystemSettings),
    onOpenUserDetails: (user) => _pushAdminUserDetails(context, user),
    onNavigateToActivity: () =>
        _replaceWith(context, AppRoutes.adminSystemActivity),
    onNavigateToMaintenanceTeams: () => _openMaintenanceTeams(context),
    onOpenProfile: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminProfile),
    onCreateUser: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminCreateUser),
    onNotificationsTap: () => _openAdminNotifications(context),
  );
}

Widget _adminCreateUser(BuildContext context) {
  return AdminCreateUserScreen(
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.adminDashboard),
    onNavigateToUsers: () =>
        _replaceWith(context, AppRoutes.adminUserManagement),
    onNavigateToRoles: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminRoleManagement),
    onNavigateToSettings: () =>
        _replaceWith(context, AppRoutes.adminSystemSettings),
    onNavigateToActivity: () =>
        _replaceWith(context, AppRoutes.adminSystemActivity),
    onNavigateToMaintenanceTeams: () => _openMaintenanceTeams(context),
    onOpenProfile: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminProfile),
    onNotificationsTap: () => _openAdminNotifications(context),
  );
}

Widget _missingRouteRecord(
  BuildContext context, {
  required String title,
  required String returnRoute,
}) {
  return Scaffold(
    appBar: AppBar(
      leading: BackButton(
        onPressed: () => _popOrReplaceWith(context, returnRoute),
      ),
      title: Text(title),
    ),
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'This item is no longer available.',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.md),
            PressScale(
              child: FilledButton(
                onPressed: () => _replaceWith(context, returnRoute),
                child: const Text('Go back'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _adminUserDetails(
  BuildContext context,
  AdminUserItem? user, {
  bool embedded = false,
  VoidCallback? onClose,
}) {
  if (user == null) {
    return _missingRouteRecord(
      context,
      title: 'User not found',
      returnRoute: AppRoutes.adminUserManagement,
    );
  }
  if (!embedded) {
    // A deep link to one user on a wide screen opens the Users split with
    // that user already in the pane; phones keep the full-page details.
    final details = user;
    return Builder(
      builder: (context) =>
          RoleSidebar.pageWidth(context) >= adminUsersSplitWidth
          ? _adminUserManagement(context, initialSelectedUser: details)
          : _adminUserDetailsScreen(context, details),
    );
  }
  return _adminUserDetailsScreen(
    context,
    user,
    embedded: true,
    onClose: onClose,
  );
}

Widget _adminUserDetailsScreen(
  BuildContext context,
  AdminUserItem user, {
  bool embedded = false,
  VoidCallback? onClose,
}) {
  return AdminUserDetailsScreen(
    user: user,
    embedded: embedded,
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.adminDashboard),
    onNavigateToUsers:
        onClose ?? () => _replaceWith(context, AppRoutes.adminUserManagement),
    onBack: () => _popOrReplaceWith(context, AppRoutes.adminUserManagement),
    onNavigateToRoles: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminRoleManagement),
    onNavigateToSettings: () =>
        _replaceWith(context, AppRoutes.adminSystemSettings),
    onNavigateToActivity: () =>
        _replaceWith(context, AppRoutes.adminSystemActivity),
    onNavigateToMaintenanceTeams: () => _openMaintenanceTeams(context),
    onOpenProfile: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminProfile),
    onNotificationsTap: () => _openAdminNotifications(context),
  );
}

Widget _adminMaintenanceTeams(
  BuildContext context, {
  MaintenanceTeam? initialSelectedTeam,
}) {
  return AdminMaintenanceTeamsScreen(
    initialState: AdminSession.instance.canManageTeams
        ? AdminMaintenanceTeamsViewState.loaded
        : AdminMaintenanceTeamsViewState.unauthorized,
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.adminDashboard),
    onNavigateToUsers: () =>
        _replaceWith(context, AppRoutes.adminUserManagement),
    onNavigateToRoles: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminRoleManagement),
    onNavigateToSettings: () =>
        _replaceWith(context, AppRoutes.adminSystemSettings),
    onNavigateToActivity: () =>
        _replaceWith(context, AppRoutes.adminSystemActivity),
    onOpenProfile: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminProfile),
    onCreateTeam: () => _pushAdminMaintenanceTeamForm(context),
    onOpenTeamDetails: (team) =>
        _pushAdminMaintenanceTeamDetails(context, team),
    initialSelectedTeam: initialSelectedTeam,
    detailsPaneBuilder: (team) =>
        _adminMaintenanceTeamDetailsScreen(context, team, embedded: true),
    onNotificationsTap: () => _openAdminNotifications(context),
  );
}

Widget _adminMaintenanceTeamForm(BuildContext context, MaintenanceTeam? team) {
  return AdminMaintenanceTeamFormScreen(
    team: team,
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.adminDashboard),
    onNavigateToUsers: () =>
        _replaceWith(context, AppRoutes.adminUserManagement),
    onNavigateToRoles: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminRoleManagement),
    onNavigateToSettings: () =>
        _replaceWith(context, AppRoutes.adminSystemSettings),
    onNavigateToActivity: () =>
        _replaceWith(context, AppRoutes.adminSystemActivity),
    onOpenProfile: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminProfile),
    onClose: () => _popOrReplaceWith(context, AppRoutes.adminMaintenanceTeams),
    onNotificationsTap: () => _openAdminNotifications(context),
  );
}

Widget _adminMaintenanceTeamDetails(
  BuildContext context,
  MaintenanceTeam? team,
) {
  if (team == null) {
    return _missingRouteRecord(
      context,
      title: 'Team not found',
      returnRoute: AppRoutes.adminMaintenanceTeams,
    );
  }
  // A link to one team on a wide screen opens the list with it beside.
  return Builder(
    builder: (context) => RoleSidebar.pageWidth(context) >= adminTeamsSplitWidth
        ? _adminMaintenanceTeams(context, initialSelectedTeam: team)
        : _adminMaintenanceTeamDetailsScreen(context, team),
  );
}

Widget _adminMaintenanceTeamDetailsScreen(
  BuildContext context,
  MaintenanceTeam team, {
  bool embedded = false,
}) {
  return AdminMaintenanceTeamDetailsScreen(
    team: team,
    embedded: embedded,
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.adminDashboard),
    onNavigateToUsers: () =>
        _replaceWith(context, AppRoutes.adminUserManagement),
    onNavigateToRoles: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminRoleManagement),
    onNavigateToSettings: () =>
        _replaceWith(context, AppRoutes.adminSystemSettings),
    onNavigateToActivity: () =>
        _replaceWith(context, AppRoutes.adminSystemActivity),
    onOpenProfile: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminProfile),
    onBackToTeams: () =>
        _popOrReplaceWith(context, AppRoutes.adminMaintenanceTeams),
    onEditTeam: (team) => _pushAdminMaintenanceTeamForm(context, team),
    onOpenUserDetails: (user) => _pushAdminUserDetails(context, user),
    onNotificationsTap: () => _openAdminNotifications(context),
  );
}

Widget _adminRoleManagement(BuildContext context) {
  return AdminRoleManagementScreen(
    // Super Admin only. The drawer hides the entry for an assembly Admin; this
    // covers a stale link.
    allowed: AdminSession.instance.isSuperAdmin,
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.adminDashboard),
    onNavigateToUsers: () =>
        _replaceWith(context, AppRoutes.adminUserManagement),
    onNavigateToSettings: () =>
        _replaceWith(context, AppRoutes.adminSystemSettings),
    onNavigateToActivity: () =>
        _replaceWith(context, AppRoutes.adminSystemActivity),
    onNavigateToMaintenanceTeams: () => _openMaintenanceTeams(context),
    onOpenProfile: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminProfile),
    onNotificationsTap: () => _openAdminNotifications(context),
  );
}

Widget _adminSystemActivity(BuildContext context) {
  // Both tiers get a real feed. The server scopes an assembly Admin to their
  // own jurisdiction, and only Super Admin sees the health strip.
  return AdminSystemActivityScreen(
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.adminDashboard),
    onNavigateToUsers: () =>
        _replaceWith(context, AppRoutes.adminUserManagement),
    onNavigateToRoles: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminRoleManagement),
    onNavigateToSettings: () =>
        _replaceWith(context, AppRoutes.adminSystemSettings),
    onNavigateToMaintenanceTeams: () => _openMaintenanceTeams(context),
    onOpenProfile: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminProfile),
    onNotificationsTap: () => _openAdminNotifications(context),
  );
}

void _openAdminNotifications(BuildContext context) {
  Navigator.of(context).pushNamed(AppRoutes.adminNotifications);
}

Widget _adminNotifications(BuildContext context) {
  return AdminNotificationsScreen(
    onBack: () => Navigator.of(context).maybePop(),
    onOpenUser: (publicId) {
      final user = AdminUserDirectory.instance.userById(publicId);
      if (user != null) _pushAdminUserDetails(context, user);
    },
  );
}

Widget _adminSystemSettings(BuildContext context) {
  return AdminSystemSettingsScreen(
    // An assembly Admin doesn't configure the platform — System Settings
    // is Super Admin-only. The bottom nav already drops this tab for
    // them; this is the fallback if the route is still reached directly.
    initialState: AdminSession.instance.isSuperAdmin
        ? AdminSystemSettingsViewState.loaded
        : AdminSystemSettingsViewState.unauthorized,
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.adminDashboard),
    onNavigateToUsers: () =>
        _replaceWith(context, AppRoutes.adminUserManagement),
    onNavigateToRoles: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminRoleManagement),
    onNavigateToActivity: () =>
        _replaceWith(context, AppRoutes.adminSystemActivity),
    onNavigateToMaintenanceTeams: () => _openMaintenanceTeams(context),
    onOpenProfile: () =>
        Navigator.of(context).pushNamed(AppRoutes.adminProfile),
    onNotificationsTap: () => _openAdminNotifications(context),
  );
}

Widget _adminProfile(BuildContext context) {
  final directory = AdminUserDirectory.instance;
  return AnimatedBuilder(
    animation: Listenable.merge([
      directory.users,
      directory.loading,
      directory.error,
    ]),
    builder: (context, _) {
      final currentUser = directory.currentUser;
      return admin.AdminProfileScreen(
        initialData: currentUser == null
            ? null
            : adminProfileFromUser(currentUser),
        initialState: currentUser != null
            ? admin.AdminProfileViewState.loaded
            : directory.error.value != null
            ? admin.AdminProfileViewState.error
            : admin.AdminProfileViewState.loading,
        onRetry: directory.refresh,
        onSaveProfile: (fullName) async {
          final scope = SessionScope.capture();
          try {
            scope.check();
            final token = await FirebaseAuth.instance.currentUser?.getIdToken();
            scope.check();
            if (token == null) return false;
            final saved = await ApiClient.instance.updateProfile(
              idToken: token,
              fullName: fullName,
            );
            scope.check();
            await directory.refresh();
            if (!scope.isCurrent) return false;
            if (saved['id'] == directory.currentApiUserId &&
                saved['fullName'] is String) {
              AdminSession.instance.updateDashboardName(
                saved['fullName'] as String,
              );
            }
            return true;
          } catch (_) {
            return false;
          }
        },
        onNavigateToDashboard: () =>
            _replaceWith(context, AppRoutes.adminDashboard),
        onNavigateToUsers: () =>
            _replaceWith(context, AppRoutes.adminUserManagement),
        onNavigateToRoles: () =>
            Navigator.of(context).pushNamed(AppRoutes.adminRoleManagement),
        onNavigateToSettings: () =>
            _replaceWith(context, AppRoutes.adminSystemSettings),
        onNavigateToActivity: () =>
            _replaceWith(context, AppRoutes.adminSystemActivity),
        onChangePassword: () =>
            Navigator.of(context).pushNamed(AppRoutes.changePassword),
        onAbout: () => Navigator.of(context).pushNamed(AppRoutes.about),
        onNavigateToMaintenanceTeams: () => _openMaintenanceTeams(context),
        onBack: () => _popOrReplaceWith(context, AppRoutes.adminDashboard),
        onNotificationsTap: () => _openAdminNotifications(context),
        onSignOut: () => signOut(context),
      );
    },
  );
}

Widget _ministryDashboard(BuildContext context) {
  final directory = MinistryDataDirectory.instance;
  return AnimatedBuilder(
    animation: Listenable.merge([
      MunicipalReportDirectory.instance.reports,
      directory.state,
      directory.revision,
    ]),
    builder: (context, _) => _withSwitchRoleButton(
      context,
      MinistryDashboardScreen(
        initialState: switch (directory.state.value) {
          _ when directory.hasLiveSnapshot => MinistryDashboardViewState.loaded,
          MinistryDataDirectoryState.loading =>
            MinistryDashboardViewState.loading,
          _ => MinistryDashboardViewState.error,
        },
        data: directory.hasLiveSnapshot ? directory.dashboard : null,
        onRefresh:
            Firebase.apps.isEmpty || FirebaseAuth.instance.currentUser == null
            ? null
            : MinistryDataDirectory.instance.refresh,
        onNavigateToAnalytics: () =>
            _replaceWith(context, AppRoutes.ministryAnalytics),
        onNavigateToMunicipalities: () =>
            _replaceWith(context, AppRoutes.ministryMunicipalPerformance),
        onNavigateToReports: () =>
            _replaceWith(context, AppRoutes.ministryReports),
        onProfileTap: () =>
            Navigator.of(context).pushNamed(AppRoutes.ministryProfile),
        onNotificationsTap: () =>
            Navigator.of(context).pushNamed(AppRoutes.ministryNotifications),
        onOpenMunicipality: (municipality) => _pushMinistryMunicipalityDetail(
          context,
          municipality.region,
          municipality.name,
        ),
      ),
    ),
  );
}

/// Rebuilds with the national records, whatever part of them changed.
Widget _withMinistryRecords(
  Widget Function(
    MinistryDataDirectory directory,
    MinistryPageState state,
    Future<void> Function()? refresh,
  )
  builder,
) {
  final directory = MinistryDataDirectory.instance;
  return AnimatedBuilder(
    animation: Listenable.merge([
      MunicipalReportDirectory.instance.reports,
      directory.state,
      directory.revision,
    ]),
    builder: (context, _) => builder(
      directory,
      switch (directory.state.value) {
        _ when directory.hasLiveSnapshot => MinistryPageState.loaded,
        MinistryDataDirectoryState.loading => MinistryPageState.loading,
        _ => MinistryPageState.error,
      },
      Firebase.apps.isEmpty || FirebaseAuth.instance.currentUser == null
          ? null
          : directory.refresh,
    ),
  );
}

void _openMinistryTab(BuildContext context, MinistryTab tab) =>
    _replaceWith(context, switch (tab) {
      MinistryTab.dashboard => AppRoutes.ministryDashboard,
      MinistryTab.analytics => AppRoutes.ministryAnalytics,
      MinistryTab.municipalities => AppRoutes.ministryMunicipalPerformance,
      MinistryTab.reports => AppRoutes.ministryReports,
    });

Widget _ministryAnalytics(BuildContext context) => _withMinistryRecords(
  (directory, state, refresh) => MinistryAnalyticsScreen(
    onOpenInsights: () =>
        Navigator.of(context).pushNamed(AppRoutes.ministryReportInsights),
    state: state,
    reports: directory.hasLiveSnapshot ? directory.reports : const [],
    onRefresh: refresh,
    onTabSelected: (tab) => _openMinistryTab(context, tab),
    onProfileTap: () =>
        Navigator.of(context).pushNamed(AppRoutes.ministryProfile),
    onNotificationsTap: () =>
        Navigator.of(context).pushNamed(AppRoutes.ministryNotifications),
  ),
);

Widget _ministryMunicipalPerformance(BuildContext context) =>
    _withMinistryRecords(
      (directory, state, refresh) => MinistryMunicipalPerformanceScreen(
        state: state,
        reports: directory.hasLiveSnapshot ? directory.reports : const [],
        areas: directory.hasLiveSnapshot ? directory.assemblies() : const [],
        onRefresh: refresh,
        onTabSelected: (tab) => _openMinistryTab(context, tab),
        onProfileTap: () =>
            Navigator.of(context).pushNamed(AppRoutes.ministryProfile),
        onNotificationsTap: () =>
            Navigator.of(context).pushNamed(AppRoutes.ministryNotifications),
        onOpenAssembly: (area) =>
            _pushMinistryMunicipalityDetail(context, area.region, area.name),
      ),
    );

Widget _ministryMunicipalityDetail(
  BuildContext context,
  RouteSettings? settings,
) {
  final query = Uri.tryParse(settings?.name ?? '')?.queryParameters ?? const {};
  return _withMinistryRecords(
    (directory, state, refresh) => MinistryMunicipalityDetailScreen(
      state: state,
      area: directory.hasLiveSnapshot
          ? directory
                .assemblies()
                .where(
                  (area) =>
                      area.name == query['name'] &&
                      area.region.name == query['region'],
                )
                .firstOrNull
          : null,
      onBack: () =>
          _popOrReplaceWith(context, AppRoutes.ministryMunicipalPerformance),
      onRetry: refresh == null ? null : () => refresh().ignore(),
      onSeeAll: () =>
          _replaceWith(context, AppRoutes.ministryMunicipalPerformance),
    ),
  );
}

Widget _ministryReports(BuildContext context) {
  final directory = MinistryDataDirectory.instance;
  return AnimatedBuilder(
    animation: Listenable.merge([
      MunicipalReportDirectory.instance.reports,
      directory.state,
      directory.revision,
    ]),
    builder: (context, _) => MinistryReportsScreen(
      initialState: switch (directory.state.value) {
        _ when directory.hasLiveSnapshot => MinistryReportsViewState.loaded,
        MinistryDataDirectoryState.loading => MinistryReportsViewState.loading,
        _ => MinistryReportsViewState.error,
      },
      data: directory.hasLiveSnapshot ? directory.reportOverview : null,
      onRefresh:
          Firebase.apps.isEmpty || FirebaseAuth.instance.currentUser == null
          ? null
          : directory.refresh,
      onNavigateToDashboard: () =>
          _replaceWith(context, AppRoutes.ministryDashboard),
      onNavigateToAnalytics: () =>
          _replaceWith(context, AppRoutes.ministryAnalytics),
      onNavigateToMunicipalities: () =>
          _replaceWith(context, AppRoutes.ministryMunicipalPerformance),
      onProfileTap: () =>
          Navigator.of(context).pushNamed(AppRoutes.ministryProfile),
      onNotificationsTap: () =>
          Navigator.of(context).pushNamed(AppRoutes.ministryNotifications),
      onViewReportInsights: () =>
          Navigator.of(context).pushNamed(AppRoutes.ministryReportInsights),
    ),
  );
}

Widget _ministryReportInsights(BuildContext context) {
  final directory = MinistryDataDirectory.instance;
  return AnimatedBuilder(
    animation: Listenable.merge([
      MunicipalReportDirectory.instance.reports,
      directory.state,
      directory.revision,
    ]),
    builder: (context, _) => MinistryReportInsightsScreen(
      initialState: switch (directory.state.value) {
        _ when directory.hasLiveSnapshot =>
          MinistryReportInsightsViewState.loaded,
        MinistryDataDirectoryState.loading =>
          MinistryReportInsightsViewState.loading,
        _ => MinistryReportInsightsViewState.error,
      },
      data: directory.hasLiveSnapshot ? directory.insights : null,
      dataForFilters: !directory.hasLiveSnapshot
          ? null
          : (dateRange, category, status) => directory.insightsFor(
              dateRange: dateRange,
              category: category,
              status: status,
            ),
      onRefresh:
          Firebase.apps.isEmpty || FirebaseAuth.instance.currentUser == null
          ? null
          : directory.refresh,
      onBack: () => _popOrReplaceWith(context, AppRoutes.ministryDashboard),
      showFocus:
          ModalRoute.of(context)?.settings.arguments ==
          MinistryReportInsightsScreen.focusArgument,
    ),
  );
}

Widget _ministryProfile(BuildContext context) {
  return ValueListenableBuilder(
    valueListenable: MinistrySession.instance.profile,
    builder: (context, profile, _) => ministry.MinistryProfileScreen(
      profile: profile,
      onBack: () => _popOrReplaceWith(context, AppRoutes.ministryDashboard),
      onChangePassword: () =>
          Navigator.of(context).pushNamed(AppRoutes.changePassword),
      onAbout: () => Navigator.of(context).pushNamed(AppRoutes.about),
      onNotificationsTap: () =>
          Navigator.of(context).pushNamed(AppRoutes.ministryNotifications),
      onLogOut: () => signOut(context),
      onSaveProfile: (fullName) async {
        final scope = SessionScope.capture();
        try {
          scope.check();
          final token = await FirebaseAuth.instance.currentUser?.getIdToken();
          scope.check();
          if (token == null) return false;
          final json = await ApiClient.instance.updateProfile(
            idToken: token,
            fullName: fullName,
          );
          scope.check();
          MinistrySession.instance.updateProfile(
            fullName: json['fullName'] as String? ?? fullName,
          );
          return true;
        } catch (_) {
          return false;
        }
      },
    ),
  );
}

Widget _ministryNotifications(BuildContext context) {
  return MinistryNotificationsScreen(
    onBack: () => Navigator.of(context).maybePop(),
    onNotificationTap: (_) => _replaceWith(context, AppRoutes.ministryReports),
  );
}

String _reportRoute(String path, String reportId) {
  return Uri(path: path, queryParameters: {'reportId': reportId}).toString();
}

void _pushMunicipalReportReview(
  BuildContext context,
  IncomingReportItem report,
) {
  if ([
    ReportStatus.assigned,
    ReportStatus.inProgress,
    ReportStatus.pendingApproval,
  ].contains(report.status)) {
    _pushMunicipalReportProgress(context, report);
    return;
  }
  Navigator.of(context).pushNamed(
    _reportRoute(AppRoutes.municipalReportReview, report.referenceId),
    arguments: report,
  );
}

/// Back to the report a step belongs to, as it stands now.
void _backToMunicipalReport(BuildContext context, IncomingReportItem report) {
  final navigator = Navigator.of(context);
  final current =
      MunicipalReportDirectory.instance.byReferenceId(report.referenceId) ??
      report;
  navigator.popUntil(
    (route) =>
        route.isFirst ||
        ![
          AppRoutes.municipalReportReview,
          AppRoutes.municipalVerification,
          AppRoutes.municipalAssignTeam,
        ].contains(Uri.tryParse(route.settings.name ?? '')?.path),
  );
  if (current.status.isClosed) {
    _pushMunicipalResolutionDetails(
      navigator.context,
      ResolvedReportItem.fromReport(current),
    );
  } else {
    _pushMunicipalReportReview(navigator.context, current);
  }
}

void _pushMunicipalVerification(
  BuildContext context,
  IncomingReportItem report,
) {
  Navigator.of(context).pushNamed(
    _reportRoute(AppRoutes.municipalVerification, report.referenceId),
    arguments: report,
  );
}

void _pushMunicipalReportProgress(
  BuildContext context,
  IncomingReportItem report,
) {
  Navigator.of(context).pushNamed(
    _reportRoute(AppRoutes.municipalReportProgress, report.referenceId),
    arguments: report,
  );
}

void _pushMunicipalResolutionDetails(
  BuildContext context,
  ResolvedReportItem report,
) {
  Navigator.of(context).pushNamed(
    _reportRoute(AppRoutes.municipalResolutionDetails, report.referenceId),
    arguments: report,
  );
}

IncomingReportItem? _incomingReportFromSettings(RouteSettings? settings) {
  final argument = settings?.arguments;
  if (argument is IncomingReportItem) return argument;

  final reports = MunicipalReportDirectory.instance.reports.value;
  final uri = Uri.tryParse(settings?.name ?? '');
  final reportId = uri?.queryParameters['reportId'];
  if (reportId != null) {
    for (final report in reports) {
      if (report.referenceId == reportId) return report;
    }
  }
  return reports.isEmpty ? null : reports.first;
}

IncomingReportItem? _activeReportFromSettings(RouteSettings? settings) {
  final argument = settings?.arguments;
  if (argument is IncomingReportItem) return argument;

  final reports = MunicipalReportDirectory.instance.reports.value;
  final uri = Uri.tryParse(settings?.name ?? '');
  final reportId = uri?.queryParameters['reportId'];
  if (reportId != null) {
    for (final report in reports) {
      if (report.referenceId == reportId) return report;
    }
  }
  return reports.isEmpty ? null : reports.first;
}

ResolvedReportItem? _resolvedReportFromSettings(RouteSettings? settings) {
  final argument = settings?.arguments;
  if (argument is ResolvedReportItem) return argument;

  final liveReports = MunicipalReportDirectory.instance.reports.value
      .where((report) => report.status == ReportStatus.resolved)
      .map(ResolvedReportItem.fromReport)
      .toList();
  final reports = liveReports;
  final uri = Uri.tryParse(settings?.name ?? '');
  final reportId = uri?.queryParameters['reportId'];
  if (reportId != null) {
    for (final report in reports) {
      if (report.referenceId == reportId) return report;
    }
  }
  return reports.isEmpty ? null : reports.first;
}

Widget _municipalDashboard(BuildContext context) {
  final directory = MunicipalReportDirectory.instance;
  return AnimatedBuilder(
    animation: Listenable.merge([
      directory.reports,
      directory.loading,
      directory.error,
      StartupConnection.instance.unreachable,
    ]),
    builder: (context, _) => _withSwitchRoleButton(
      context,
      MunicipalDashboardScreen(
        data: MunicipalDashboardData.current(),
        initialState: directory.firstLoad
            ? MunicipalDashboardViewState.loading
            : directory.nothingLoaded
            ? MunicipalDashboardViewState.error
            : directory.reports.value.isEmpty
            ? MunicipalDashboardViewState.empty
            : MunicipalDashboardViewState.loaded,
        onNavigateToInbox: () =>
            _replaceWith(context, AppRoutes.municipalInbox),
        onNavigateToActiveReports: () =>
            _replaceWith(context, AppRoutes.municipalActiveReports),
        onNavigateToResolvedReports: () =>
            _replaceWith(context, AppRoutes.municipalResolvedReports),
        onProfileTap: () =>
            Navigator.of(context).pushNamed(AppRoutes.municipalProfile),
        onNotificationsTap: () =>
            Navigator.of(context).pushNamed(AppRoutes.municipalNotifications),
        onReportTap: (report) => _pushMunicipalReportReview(context, report),
      ),
    ),
  );
}

Widget _municipalInbox(BuildContext context) {
  return MunicipalInboxScreen(
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.municipalDashboard),
    onNavigateToActiveReports: () =>
        _replaceWith(context, AppRoutes.municipalActiveReports),
    onNavigateToResolvedReports: () =>
        _replaceWith(context, AppRoutes.municipalResolvedReports),
    onProfileTap: () =>
        Navigator.of(context).pushNamed(AppRoutes.municipalProfile),
    onNotificationsTap: () =>
        Navigator.of(context).pushNamed(AppRoutes.municipalNotifications),
    onReportTap: (report) => _pushMunicipalReportReview(context, report),
  );
}

Widget _municipalActiveReports(BuildContext context) {
  return MunicipalActiveReportsScreen(
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.municipalDashboard),
    onNavigateToInbox: () => _replaceWith(context, AppRoutes.municipalInbox),
    onNavigateToResolvedReports: () =>
        _replaceWith(context, AppRoutes.municipalResolvedReports),
    onProfileTap: () =>
        Navigator.of(context).pushNamed(AppRoutes.municipalProfile),
    onNotificationsTap: () =>
        Navigator.of(context).pushNamed(AppRoutes.municipalNotifications),
    onReportTap: (report) => _pushMunicipalReportProgress(context, report),
  );
}

Widget _municipalResolvedReports(BuildContext context) {
  return MunicipalResolvedReportsScreen(
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.municipalDashboard),
    onNavigateToInbox: () => _replaceWith(context, AppRoutes.municipalInbox),
    onNavigateToActiveReports: () =>
        _replaceWith(context, AppRoutes.municipalActiveReports),
    onNotificationsTap: () =>
        Navigator.of(context).pushNamed(AppRoutes.municipalNotifications),
    onProfileTap: () =>
        Navigator.of(context).pushNamed(AppRoutes.municipalProfile),
    onReportTap: (report) => _pushMunicipalResolutionDetails(context, report),
  );
}

Widget _municipalReportReview(
  BuildContext context,
  IncomingReportItem? report,
) {
  if (report == null) {
    return _missingRouteRecord(
      context,
      title: 'Report not found',
      returnRoute: AppRoutes.municipalInbox,
    );
  }
  return MunicipalReportReviewScreen(
    referenceId: report.referenceId,
    status: report.status,
    onBack: () => _popOrReplaceWith(context, AppRoutes.municipalInbox),
    onBackToInbox: () => _backTo(context, AppRoutes.municipalInbox),
    onOpenVerification: () => _pushMunicipalVerification(context, report),
  );
}

Widget _municipalVerification(
  BuildContext context,
  IncomingReportItem? report,
) {
  if (report == null) {
    return _missingRouteRecord(
      context,
      title: 'Report not found',
      returnRoute: AppRoutes.municipalInbox,
    );
  }
  return MunicipalVerificationScreen(
    referenceId: report.referenceId,
    status: report.status,
    onBack: () => _popOrReplaceWith(context, AppRoutes.municipalReportReview),
    onBackToInbox: () => _backTo(context, AppRoutes.municipalInbox),
    onBackToReport: () => _backToMunicipalReport(context, report),
    onAssignTeam: () => Navigator.of(context).pushNamed(
      _reportRoute(AppRoutes.municipalAssignTeam, report.referenceId),
      arguments: report,
    ),
  );
}

Widget _municipalAssignTeam(BuildContext context, IncomingReportItem? report) {
  if (report == null) {
    return _missingRouteRecord(
      context,
      title: 'Report not found',
      returnRoute: AppRoutes.municipalInbox,
    );
  }
  // The team that has the job is being changed, not the first one chosen.
  final changing =
      report.status == ReportStatus.assigned ||
      report.status == ReportStatus.inProgress;
  return MunicipalAssignTeamScreen(
    referenceId: report.referenceId,
    status: report.status,
    initialState: MaintenanceTeamDirectory.instance.teams.value.isNotEmpty
        ? MunicipalAssignTeamViewState.loaded
        : MaintenanceTeamDirectory.instance.hasMunicipalSnapshot
        ? MunicipalAssignTeamViewState.empty
        : MunicipalAssignTeamViewState.loading,
    onBack: () => _popOrReplaceWith(
      context,
      changing
          ? AppRoutes.municipalActiveReports
          : AppRoutes.municipalVerification,
    ),
    onBackToList: () => _backTo(
      context,
      changing ? AppRoutes.municipalActiveReports : AppRoutes.municipalInbox,
    ),
    onBackToReport: () => _backToMunicipalReport(context, report),
  );
}

Widget _municipalReportProgress(
  BuildContext context,
  IncomingReportItem? report,
) {
  if (report == null) {
    return _missingRouteRecord(
      context,
      title: 'Report not found',
      returnRoute: AppRoutes.municipalActiveReports,
    );
  }
  return MunicipalReportProgressScreen(
    referenceId: report.referenceId,
    status: report.status,
    onBack: () => _popOrReplaceWith(context, AppRoutes.municipalActiveReports),
    onBackToActive: () => _backTo(context, AppRoutes.municipalActiveReports),
    onChangeTeam: () => Navigator.of(context).pushNamed(
      _reportRoute(AppRoutes.municipalAssignTeam, report.referenceId),
      arguments:
          MunicipalReportDirectory.instance.byReferenceId(report.referenceId) ??
          report,
    ),
    onOpenReview: () => Navigator.of(context).pushReplacementNamed(
      _reportRoute(AppRoutes.municipalReportReview, report.referenceId),
      arguments:
          MunicipalReportDirectory.instance.byReferenceId(report.referenceId) ??
          report,
    ),
    // In place of this page, so Back doesn't walk through a finished step.
    onOpenClosed: () => Navigator.of(context).pushReplacementNamed(
      _reportRoute(AppRoutes.municipalResolutionDetails, report.referenceId),
      arguments: ResolvedReportItem.fromReport(
        MunicipalReportDirectory.instance.byReferenceId(report.referenceId) ??
            report,
      ),
    ),
  );
}

Widget _municipalResolutionDetails(
  BuildContext context,
  ResolvedReportItem? report,
) {
  if (report == null) {
    return _missingRouteRecord(
      context,
      title: 'Report not found',
      returnRoute: AppRoutes.municipalResolvedReports,
    );
  }
  final directory = MunicipalReportDirectory.instance;
  return ValueListenableBuilder(
    valueListenable: directory.reports,
    builder: (context, _, _) {
      final current = directory.byReferenceId(report.referenceId);
      // Reopened, here or on another device: its review page takes over.
      if (current?.apiId != null && !current!.status.isClosed) {
        return _municipalReportReview(context, current);
      }
      return MunicipalResolutionDetailsScreen(
        data: current?.apiId == null
            ? report
            : ResolvedReportItem.fromReport(current!),
        onReopened: () => _openReportInReview(context, report.referenceId),
        onBack: () =>
            _popOrReplaceWith(context, AppRoutes.municipalResolvedReports),
        onBackToClosed: () =>
            _backTo(context, AppRoutes.municipalResolvedReports),
      );
    },
  );
}

/// A combine was undone, so the report is open again: its review page takes
/// the closed page's place.
Future<void> _openReportInReview(BuildContext context, String reference) async {
  final directory = MunicipalReportDirectory.instance;
  try {
    await directory.refresh();
  } catch (_) {
    // The undo is saved. Without a fresh copy the list shows it later.
  }
  if (!context.mounted) return;
  final report = directory.byReferenceId(reference);
  if (report == null || report.status.isClosed) {
    _popOrReplaceWith(context, AppRoutes.municipalResolvedReports);
    return;
  }
  Navigator.of(context).pushReplacementNamed(
    _reportRoute(AppRoutes.municipalReportReview, reference),
    arguments: report,
  );
}

Widget _municipalProfile(BuildContext context) {
  return municipal.MunicipalProfileScreen(
    initialProfile: MunicipalSession.instance.profile.value,
    onBack: () => _popOrReplaceWith(context, AppRoutes.municipalDashboard),
    onChangePassword: () =>
        Navigator.of(context).pushNamed(AppRoutes.changePassword),
    onAbout: () => Navigator.of(context).pushNamed(AppRoutes.about),
    onLogOut: () => signOut(context),
    onSaveProfile: (fullName) async {
      final scope = SessionScope.capture();
      try {
        scope.check();
        final token = await FirebaseAuth.instance.currentUser?.getIdToken();
        scope.check();
        if (token == null) return false;
        await ApiClient.instance.updateProfile(
          idToken: token,
          fullName: fullName,
        );
        scope.check();
        MunicipalSession.instance.updateName(fullName);
        return true;
      } catch (_) {
        return false;
      }
    },
  );
}

Widget _municipalNotifications(BuildContext context) {
  return MunicipalNotificationsScreen(
    onBack: () => Navigator.of(context).maybePop(),
    onOpenReport: (referenceId) {
      final report = MunicipalReportDirectory.instance.byReferenceId(
        referenceId,
      );
      if (report == null) return;
      switch (report.status) {
        case ReportStatus.resolved || ReportStatus.rejected:
          _pushMunicipalResolutionDetails(
            context,
            ResolvedReportItem.fromReport(report),
          );
        case ReportStatus.assigned ||
            ReportStatus.inProgress ||
            ReportStatus.pendingApproval:
          _pushMunicipalReportProgress(context, report);
        case ReportStatus.submitted || ReportStatus.underReview:
          _pushMunicipalReportReview(context, report);
      }
    },
  );
}

Widget _maintenanceDashboard(BuildContext context) {
  return _withSwitchRoleButton(
    context,
    maintenance_dashboard.DashboardScreen(
      onNavigateToTasks: () =>
          _replaceWith(context, AppRoutes.maintenanceAssignedTasks),
      onNavigateToProfile: () =>
          _replaceWith(context, AppRoutes.maintenanceProfile),
      onNavigateToTeam: () => _replaceWith(context, AppRoutes.maintenanceTeam),
      onNotificationsTap: () =>
          Navigator.of(context).pushNamed(AppRoutes.maintenanceNotifications),
      onOpenTaskDetails: (taskId) =>
          _pushMaintenanceTaskDetails(context, taskId),
    ),
  );
}

Widget _maintenanceAssignedTasks(BuildContext context) {
  return maintenance_tasks.AssignedTasksScreen(
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.maintenanceDashboard),
    onNavigateToProfile: () =>
        _replaceWith(context, AppRoutes.maintenanceProfile),
    onNavigateToTeam: () => _replaceWith(context, AppRoutes.maintenanceTeam),
    onNotificationsTap: () =>
        Navigator.of(context).pushNamed(AppRoutes.maintenanceNotifications),
    onOpenTaskDetails: (taskId) => _pushMaintenanceTaskDetails(context, taskId),
    onUpdateTask: (taskId) => _pushMaintenanceUpdateProgress(context, taskId),
  );
}

Widget _maintenanceTaskDetails(BuildContext context, String? taskId) {
  return MaintenanceTaskAccess(
    taskId: taskId,
    onBack: () =>
        _popOrReplaceWith(context, AppRoutes.maintenanceAssignedTasks),
    builder: (context, task) => maintenance_details.TaskDetailsScreen(
      task: task,
      onBack: () =>
          _popOrReplaceWith(context, AppRoutes.maintenanceAssignedTasks),
      onUpdateProgress: () => _pushMaintenanceUpdateProgress(context, task.id),
    ),
  );
}

Widget _maintenanceUpdateProgress(BuildContext context, String? taskId) {
  return MaintenanceTaskAccess(
    taskId: taskId,
    onBack: () =>
        _popOrReplaceWith(context, AppRoutes.maintenanceAssignedTasks),
    builder: (context, task) => maintenance_progress.UpdateProgressScreen(
      task: task,
      onBack: () =>
          _popOrReplaceWith(context, AppRoutes.maintenanceAssignedTasks),
      onTaskCompleted: (taskId) =>
          _pushMaintenanceTaskCompleted(context, taskId),
    ),
  );
}

Widget _maintenanceTaskCompleted(BuildContext context, String? taskId) {
  return MaintenanceTaskAccess(
    taskId: taskId,
    onBack: () =>
        _popOrReplaceWith(context, AppRoutes.maintenanceAssignedTasks),
    builder: (context, task) => maintenance_completed.TaskCompletedScreen(
      task: task,
      onBackToTasks: () => _backTo(context, AppRoutes.maintenanceAssignedTasks),
      onViewTask: () {
        var foundDetails = false;
        Navigator.of(context).popUntil((route) {
          foundDetails =
              Uri.tryParse(route.settings.name ?? '')?.path ==
              AppRoutes.maintenanceTaskDetails;
          return foundDetails || route.isFirst;
        });
        if (!foundDetails) {
          Navigator.of(context).pushReplacementNamed(
            Uri(
              path: AppRoutes.maintenanceTaskDetails,
              queryParameters: {'taskId': task.id},
            ).toString(),
          );
        }
      },
    ),
  );
}

Widget _maintenanceTeam(BuildContext context) {
  return maintenance_team.TeamScreen(
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.maintenanceDashboard),
    onNavigateToTasks: () =>
        _replaceWith(context, AppRoutes.maintenanceAssignedTasks),
    onNavigateToProfile: () =>
        _replaceWith(context, AppRoutes.maintenanceProfile),
    onNotificationsTap: () =>
        Navigator.of(context).pushNamed(AppRoutes.maintenanceNotifications),
  );
}

Widget _maintenanceProfile(BuildContext context) {
  return maintenance_profile.ProfileScreen(
    onRefresh: MaintenanceSession.instance.refresh,
    onNavigateToDashboard: () =>
        _replaceWith(context, AppRoutes.maintenanceDashboard),
    onNavigateToTasks: () =>
        _replaceWith(context, AppRoutes.maintenanceAssignedTasks),
    onNavigateToTeam: () => _replaceWith(context, AppRoutes.maintenanceTeam),
    onNotificationsTap: () =>
        Navigator.of(context).pushNamed(AppRoutes.maintenanceNotifications),
    onChangePassword: () =>
        Navigator.of(context).pushNamed(AppRoutes.changePassword),
    onAbout: () => Navigator.of(context).pushNamed(AppRoutes.about),
    onLogOut: () => signOut(context),
    onSaveProfile: (fullName) async {
      final scope = SessionScope.capture();
      try {
        scope.check();
        final token = await FirebaseAuth.instance.currentUser?.getIdToken();
        scope.check();
        if (token == null) return false;
        final json = await ApiClient.instance.updateProfile(
          idToken: token,
          fullName: fullName,
        );
        scope.check();
        MaintenanceSession.instance.updateProfile(
          fullName: json['fullName'] as String? ?? fullName,
        );
        return true;
      } catch (_) {
        return false;
      }
    },
  );
}

Widget _maintenanceNotifications(BuildContext context) {
  return MaintenanceNotificationsScreen(
    onBack: () => Navigator.of(context).maybePop(),
    onOpenTask: (taskId) => _pushMaintenanceTaskDetails(context, taskId),
  );
}

void _pushMaintenanceTaskDetails(BuildContext context, String taskId) {
  final route = Uri(
    path: AppRoutes.maintenanceTaskDetails,
    queryParameters: {'taskId': taskId},
  ).toString();
  Navigator.of(context).pushNamed(route);
}

void _pushMaintenanceUpdateProgress(BuildContext context, String taskId) {
  final route = Uri(
    path: AppRoutes.maintenanceUpdateProgress,
    queryParameters: {'taskId': taskId},
  ).toString();
  Navigator.of(context).pushNamed(route);
}

void _pushMaintenanceTaskCompleted(BuildContext context, String taskId) {
  final route = Uri(
    path: AppRoutes.maintenanceTaskCompleted,
    queryParameters: {'taskId': taskId},
  ).toString();
  Navigator.of(context).pushReplacementNamed(route);
}

String? _maintenanceTaskIdFromSettings(RouteSettings? settings) {
  final uri = Uri.tryParse(settings?.name ?? '');
  final taskId = uri?.queryParameters['taskId'];
  if (taskId != null) return taskId;
  // Bare routes are supported only by the offline design previews.
  if (Firebase.apps.isNotEmpty) return null;
  final tasks = MaintenanceTaskDirectory.instance.tasks.value;
  return tasks.isEmpty ? null : tasks.first.id;
}
