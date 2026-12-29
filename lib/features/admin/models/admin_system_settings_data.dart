/// Fixed option list for ADM-007's one remaining dropdown field — a small,
/// closed set with no real-world source of truth to model as anything
/// richer than a plain string list.
const List<String> kSessionTimeoutOptions = [
  '15 minutes',
  '30 minutes',
  '60 minutes',
];

/// Report photo limits a Super Admin can choose. They can only go below the
/// API's fixed ceilings of five photos and 10 MB.
const int kMaxReportPhotosCeiling = 5;
const int kMaxPhotoSizeMbCeiling = 10;
const List<int> kReportPhotoCountOptions = [2, 3, 4, 5];
const List<int> kPhotoSizeMbOptions = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];

/// The most SMS codes sent in one day, as offered in System Settings. A figure
/// the API has that isn't here shows as its own choice.
const List<int> kSmsDailyLimitOptions = [
  500,
  1000,
  2000,
  3000,
  5000,
  10000,
  20000,
];

/// The outcome of a "Save Changes" attempt — separate from
/// [AdminSystemSettingsViewState] (the screen's own load state) the same
/// way Role Management's Validation/Success frames were kept out of its
/// top-level state enum: these are transient results of an in-place
/// interaction, not distinct ways the whole screen can render.
///
/// No [validationError] value — every field here is a switch or a
/// closed-set dropdown, always populated, so there's nothing left that
/// could ever actually fail validation. [failed] is reachable for real now
/// (a network error, or the backend 403ing a non-Super-Admin session) —
/// [AdminSystemSettingsScreen.initialSaveState] remains as a preview/test
/// hook for the same "Update Failed" copy, same as every other screen's
/// `initialState` mechanism, not the only way to reach it anymore.
enum SystemSettingsSaveState { idle, saving, saved, failed }

/// All the fields on ADM-007 System Settings.
///
/// The approved frame's "Platform Name" field was dropped entirely — this
/// app has exactly one deployment ("CivicVoice," the national platform
/// being pitched), so an editable platform name has no real admin who'd
/// ever need to touch it. If this ever becomes a genuinely white-labelled,
/// multi-deployment product, that's the point to reconsider adding it back.
///
/// Also dropped, in a later pass: "Default Language" (no per-field state
/// left to hold — genuinely inert everywhere, same as every module's
/// profile "Language" row, not just disabled-looking), "Enforce two-factor
/// authentication" (2FA is out of scope for this system entirely), "Audit
/// log retention"/"Backup schedule" (no real storage or server-side backup
/// process for either to govern — see the removed "Data Retention"
/// section's own history).
class SystemSettingsData {
  const SystemSettingsData({
    required this.maintenanceMode,
    required this.sessionTimeout,
    required this.auditLogging,
    required this.publicStatusPage,
    required this.allowNewAccountCreation,
    this.maintenanceSupported = false,
    this.maintenanceMessage = '',
    this.maintenanceWindowSupported = false,
    this.maintenanceWindowStart,
    this.maintenanceWindowEnd,
    this.reportsPausedSupported = false,
    this.reportsPaused = false,
    this.reportsPausedMessage = '',
    this.minAppVersionSupported = false,
    this.minAppVersion = '',
    this.announcementSupported = false,
    this.announcementMessage = '',
    this.sendAnnouncementPush = false,
    this.signupsPausedSupported = false,
    this.signupsPaused = false,
    this.gideonSupported = false,
    this.gideonEnabled = false,
    this.smsSupported = false,
    this.smsCodesEnabled = true,
    this.smsDailyLimit = 2000,
    this.evidenceLimitsSupported = false,
    this.maxReportPhotos = kMaxReportPhotosCeiling,
    this.maxPhotoSizeMb = kMaxPhotoSizeMbCeiling,
    this.supportContactSupported = false,
    this.supportEmail = '',
    this.supportPhone = '',
  });

  /// Max lengths of [supportEmail] and [supportPhone], matching
  /// civic_voice_api.
  static const supportEmailMax = 254;
  static const supportPhoneMax = 24;

  /// Max length of [announcementMessage], matching civic_voice_api.
  static const announcementMessageMax = 280;

  /// True when the API's settings response carries `announcementMessage`.
  final bool announcementSupported;

  /// Shown to everyone as a banner they can close. Empty means none.
  final String announcementMessage;

  /// Draft only: also send a new or changed announcement to every phone.
  /// Never read from the API, so a saved draft always comes back false.
  final bool sendAnnouncementPush;

  /// True when [announcementMessage] differs from [original]'s.
  bool announcementChangedFrom(SystemSettingsData original) =>
      announcementMessage.trim() != original.announcementMessage.trim();

  /// Limits on a planned window, matching civic_voice_api.
  static const maintenanceWindowLeadMaxDays = 90;
  static const maintenanceWindowLengthMaxDays = 7;

  /// Max length of [maintenanceMessage], matching civic_voice_api.
  static const maintenanceMessageMax = 280;

  /// Max length of [reportsPausedMessage], matching civic_voice_api.
  static const reportsPausedMessageMax = 280;

  /// True when the API's settings response carries `reportsPaused`.
  final bool reportsPausedSupported;

  /// Real when [reportsPausedSupported]: while on, nobody can send a new
  /// report. Sign-in, tracking and confirming an existing issue still work.
  final bool reportsPaused;

  /// Shown to citizens while reports are paused. Empty means the default.
  final String reportsPausedMessage;

  /// True when the API's settings response carries `signupsPaused`.
  final bool signupsPausedSupported;

  /// Real when [signupsPausedSupported]: while on, nobody can create a
  /// citizen account or start a guest session. Existing accounts keep
  /// working, and staff accounts follow [allowNewAccountCreation].
  final bool signupsPaused;

  /// True when the API's settings response carries `gideonEnabled`.
  final bool gideonSupported;
  final bool gideonEnabled;

  /// True when the API's settings response carries both SMS code fields.
  final bool smsSupported;

  /// While off, no SMS code is sent: nobody can sign up, or reset or change a
  /// password. Password sign-in keeps working.
  final bool smsCodesEnabled;

  /// The most SMS codes sent in one day, for everyone together.
  final int smsDailyLimit;

  /// True when the API's settings response carries both photo limits.
  final bool evidenceLimitsSupported;

  /// Most photos a citizen can attach to one report (2 to 5).
  final int maxReportPhotos;

  /// Largest report or completion photo the API accepts, in MB (1 to 10).
  final int maxPhotoSizeMb;

  /// True when the API's settings response carries both support fields.
  final bool supportContactSupported;

  /// Support contact shown on the maintenance page. Empty means none.
  final String supportEmail;
  final String supportPhone;

  /// True when the API's settings response carries `minAppVersion`.
  final bool minAppVersionSupported;

  /// The oldest phone app version (major.minor.patch) allowed to use the
  /// API. Empty means no minimum. The web is never blocked by it.
  final String minAppVersion;

  /// Real when [maintenanceSupported]: while on, only Super Admins can use
  /// CivicVoice (the API returns 503 MAINTENANCE to everyone else). Against
  /// an API without maintenance fields the row stays a Coming Soon switch.
  final bool maintenanceMode;

  /// True when the API's settings response carries maintenance fields.
  final bool maintenanceSupported;

  /// Shown to everyone on the maintenance page. Empty means the default.
  final String maintenanceMessage;

  /// True when the API's settings response carries the planned-window
  /// fields.
  final bool maintenanceWindowSupported;

  /// A planned maintenance window, in local time. Both null when none is
  /// set, or when the last one already ended.
  final DateTime? maintenanceWindowStart;
  final DateTime? maintenanceWindowEnd;

  bool get hasMaintenanceWindow =>
      maintenanceWindowStart != null || maintenanceWindowEnd != null;

  bool sameMaintenanceWindow(SystemSettingsData other) =>
      other.maintenanceWindowStart == maintenanceWindowStart &&
      other.maintenanceWindowEnd == maintenanceWindowEnd;

  /// Mirrors the API's checks so the form can say what is wrong before
  /// saving. Null when the window is valid or not set.
  String? maintenanceWindowError([DateTime? now]) {
    final start = maintenanceWindowStart;
    final end = maintenanceWindowEnd;
    if (start == null && end == null) return null;
    if (start == null || end == null) {
      return 'Set both a start and an end, or clear the window.';
    }
    final current = now ?? DateTime.now();
    if (!end.isAfter(start)) return 'The window must end after it starts.';
    if (!end.isAfter(current)) return 'The window must end in the future.';
    if (start.difference(current) >
        const Duration(days: maintenanceWindowLeadMaxDays)) {
      return 'The window must start within $maintenanceWindowLeadMaxDays days.';
    }
    if (end.difference(start) >
        const Duration(days: maintenanceWindowLengthMaxDays)) {
      return 'The window can last at most $maintenanceWindowLengthMaxDays days.';
    }
    return null;
  }

  /// Real: [IdleSessionTimer] reads this to decide how long the app can
  /// sit untouched before signing the session out.
  final String sessionTimeout;

  /// Real: gates whether [AdminSystemActivityScreen] shows its activity
  /// feed at all, via [AdminSystemSettingsDirectory].
  final bool auditLogging;

  /// Genuinely inert, same caveat as [maintenanceMode] — no public status
  /// page exists yet.
  final bool publicStatusPage;

  /// Real: gates whether Admin Create User's form actually submits, via
  /// [AdminSystemSettingsDirectory].
  final bool allowNewAccountCreation;

  /// Builds only from a complete civic_voice_api GET/PATCH
  /// /api/admin/settings response. The unsupported Coming Soon rows are
  /// deliberately fixed, disabled presentation values; they are not settings
  /// claimed to have been read from the server.
  factory SystemSettingsData.fromApi(Map<String, dynamic> json) {
    final sessionTimeout = json['sessionTimeout'];
    final auditLogging = json['auditLogging'];
    final allowNewAccountCreation = json['allowNewAccountCreation'];
    if (sessionTimeout is! String ||
        !kSessionTimeoutOptions.contains(sessionTimeout) ||
        auditLogging is! bool ||
        allowNewAccountCreation is! bool) {
      throw const FormatException('System settings response is incomplete');
    }
    final maintenanceMode = json['maintenanceMode'];
    final maintenanceMessage = json['maintenanceMessage'];
    final supported = json.containsKey('maintenanceMode');
    if (supported &&
        (maintenanceMode is! bool ||
            (maintenanceMessage != null && maintenanceMessage is! String))) {
      throw const FormatException('Maintenance settings are invalid');
    }
    final windowSupported = json.containsKey('maintenanceWindowStart');
    final rawStart = json['maintenanceWindowStart'];
    final rawEnd = json['maintenanceWindowEnd'];
    if (windowSupported &&
        ((rawStart != null && rawStart is! String) ||
            (rawEnd != null && rawEnd is! String))) {
      throw const FormatException('Maintenance window is invalid');
    }
    final pausedSupported = json.containsKey('reportsPaused');
    final reportsPaused = json['reportsPaused'];
    final pausedMessage = json['reportsPausedMessage'];
    if (pausedSupported &&
        (reportsPaused is! bool ||
            (pausedMessage != null && pausedMessage is! String))) {
      throw const FormatException('Report pause settings are invalid');
    }
    final signupsSupported = json.containsKey('signupsPaused');
    final signupsPaused = json['signupsPaused'];
    if (signupsSupported && signupsPaused is! bool) {
      throw const FormatException('Sign-up pause setting is invalid');
    }
    final gideonSupported = json.containsKey('gideonEnabled');
    final gideonEnabled = json['gideonEnabled'];
    if (gideonSupported && gideonEnabled is! bool) {
      throw const FormatException('Gideon setting is invalid');
    }
    final smsSupported =
        json.containsKey('smsCodesEnabled') &&
        json.containsKey('smsDailyLimit');
    final smsCodesEnabled = json['smsCodesEnabled'];
    final smsDailyLimit = json['smsDailyLimit'];
    if (smsSupported &&
        (smsCodesEnabled is! bool ||
            smsDailyLimit is! int ||
            smsDailyLimit < 1)) {
      throw const FormatException('SMS code settings are invalid');
    }
    final limitsSupported =
        json.containsKey('maxReportPhotos') &&
        json.containsKey('maxPhotoSizeMb');
    final maxPhotos = json['maxReportPhotos'];
    final maxSize = json['maxPhotoSizeMb'];
    if (limitsSupported &&
        (maxPhotos is! int ||
            !kReportPhotoCountOptions.contains(maxPhotos) ||
            maxSize is! int ||
            !kPhotoSizeMbOptions.contains(maxSize))) {
      throw const FormatException('Report photo limits are invalid');
    }
    final supportSupported =
        json.containsKey('supportEmail') && json.containsKey('supportPhone');
    final supportEmail = json['supportEmail'];
    final supportPhone = json['supportPhone'];
    if (supportSupported &&
        ((supportEmail != null && supportEmail is! String) ||
            (supportPhone != null && supportPhone is! String))) {
      throw const FormatException('Support contact is invalid');
    }
    final announcementSupported = json.containsKey('announcementMessage');
    final announcementMessage = json['announcementMessage'];
    if (announcementSupported &&
        announcementMessage != null &&
        announcementMessage is! String) {
      throw const FormatException('Announcement is invalid');
    }
    final versionSupported = json.containsKey('minAppVersion');
    final minVersion = json['minAppVersion'];
    if (versionSupported && minVersion != null && minVersion is! String) {
      throw const FormatException('Minimum app version is invalid');
    }
    final windowStart = rawStart is String
        ? DateTime.tryParse(rawStart)?.toLocal()
        : null;
    final windowEnd = rawEnd is String
        ? DateTime.tryParse(rawEnd)?.toLocal()
        : null;
    final windowLive =
        windowStart != null &&
        windowEnd != null &&
        windowEnd.isAfter(DateTime.now());
    return SystemSettingsData(
      maintenanceMode: supported && maintenanceMode == true,
      maintenanceSupported: supported,
      maintenanceMessage: supported && maintenanceMessage is String
          ? maintenanceMessage
          : '',
      maintenanceWindowSupported: windowSupported,
      maintenanceWindowStart: windowLive ? windowStart : null,
      maintenanceWindowEnd: windowLive ? windowEnd : null,
      reportsPausedSupported: pausedSupported,
      reportsPaused: pausedSupported && reportsPaused == true,
      reportsPausedMessage: pausedSupported && pausedMessage is String
          ? pausedMessage
          : '',
      signupsPausedSupported: signupsSupported,
      signupsPaused: signupsSupported && signupsPaused == true,
      gideonSupported: gideonSupported,
      gideonEnabled: gideonSupported && gideonEnabled == true,
      smsSupported: smsSupported,
      smsCodesEnabled: !smsSupported || smsCodesEnabled == true,
      smsDailyLimit: smsSupported ? smsDailyLimit as int : 2000,
      evidenceLimitsSupported: limitsSupported,
      maxReportPhotos: limitsSupported
          ? maxPhotos as int
          : kMaxReportPhotosCeiling,
      maxPhotoSizeMb: limitsSupported ? maxSize as int : kMaxPhotoSizeMbCeiling,
      minAppVersionSupported: versionSupported,
      minAppVersion: versionSupported && minVersion is String ? minVersion : '',
      supportContactSupported: supportSupported,
      supportEmail: supportEmail is String ? supportEmail : '',
      supportPhone: supportPhone is String ? supportPhone : '',
      announcementSupported: announcementSupported,
      announcementMessage: announcementMessage is String
          ? announcementMessage
          : '',
      sessionTimeout: sessionTimeout,
      auditLogging: auditLogging,
      publicStatusPage: false,
      allowNewAccountCreation: allowNewAccountCreation,
    );
  }

  SystemSettingsData copyWith({
    bool? maintenanceMode,
    String? sessionTimeout,
    bool? auditLogging,
    bool? publicStatusPage,
    bool? allowNewAccountCreation,
    String? maintenanceMessage,
    DateTime? maintenanceWindowStart,
    DateTime? maintenanceWindowEnd,
    bool clearMaintenanceWindow = false,
    bool? reportsPaused,
    String? reportsPausedMessage,
    String? minAppVersion,
    String? announcementMessage,
    bool? sendAnnouncementPush,
    bool? signupsPaused,
    bool? gideonEnabled,
    bool? smsCodesEnabled,
    int? smsDailyLimit,
    int? maxReportPhotos,
    int? maxPhotoSizeMb,
    String? supportEmail,
    String? supportPhone,
  }) {
    return SystemSettingsData(
      maintenanceMode: maintenanceMode ?? this.maintenanceMode,
      sessionTimeout: sessionTimeout ?? this.sessionTimeout,
      auditLogging: auditLogging ?? this.auditLogging,
      publicStatusPage: publicStatusPage ?? this.publicStatusPage,
      allowNewAccountCreation:
          allowNewAccountCreation ?? this.allowNewAccountCreation,
      maintenanceSupported: maintenanceSupported,
      maintenanceMessage: maintenanceMessage ?? this.maintenanceMessage,
      maintenanceWindowSupported: maintenanceWindowSupported,
      maintenanceWindowStart: clearMaintenanceWindow
          ? null
          : maintenanceWindowStart ?? this.maintenanceWindowStart,
      maintenanceWindowEnd: clearMaintenanceWindow
          ? null
          : maintenanceWindowEnd ?? this.maintenanceWindowEnd,
      reportsPausedSupported: reportsPausedSupported,
      reportsPaused: reportsPaused ?? this.reportsPaused,
      reportsPausedMessage: reportsPausedMessage ?? this.reportsPausedMessage,
      minAppVersionSupported: minAppVersionSupported,
      minAppVersion: minAppVersion ?? this.minAppVersion,
      announcementSupported: announcementSupported,
      announcementMessage: announcementMessage ?? this.announcementMessage,
      sendAnnouncementPush: sendAnnouncementPush ?? this.sendAnnouncementPush,
      signupsPausedSupported: signupsPausedSupported,
      signupsPaused: signupsPaused ?? this.signupsPaused,
      gideonSupported: gideonSupported,
      gideonEnabled: gideonEnabled ?? this.gideonEnabled,
      smsSupported: smsSupported,
      smsCodesEnabled: smsCodesEnabled ?? this.smsCodesEnabled,
      smsDailyLimit: smsDailyLimit ?? this.smsDailyLimit,
      evidenceLimitsSupported: evidenceLimitsSupported,
      maxReportPhotos: maxReportPhotos ?? this.maxReportPhotos,
      maxPhotoSizeMb: maxPhotoSizeMb ?? this.maxPhotoSizeMb,
      supportContactSupported: supportContactSupported,
      supportEmail: supportEmail ?? this.supportEmail,
      supportPhone: supportPhone ?? this.supportPhone,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SystemSettingsData &&
      other.maintenanceMode == maintenanceMode &&
      other.sessionTimeout == sessionTimeout &&
      other.auditLogging == auditLogging &&
      other.publicStatusPage == publicStatusPage &&
      other.allowNewAccountCreation == allowNewAccountCreation &&
      other.maintenanceSupported == maintenanceSupported &&
      other.maintenanceMessage == maintenanceMessage &&
      other.maintenanceWindowSupported == maintenanceWindowSupported &&
      sameMaintenanceWindow(other) &&
      other.reportsPausedSupported == reportsPausedSupported &&
      other.reportsPaused == reportsPaused &&
      other.reportsPausedMessage == reportsPausedMessage &&
      other.minAppVersionSupported == minAppVersionSupported &&
      other.minAppVersion == minAppVersion &&
      other.announcementSupported == announcementSupported &&
      other.announcementMessage == announcementMessage &&
      other.sendAnnouncementPush == sendAnnouncementPush &&
      other.signupsPausedSupported == signupsPausedSupported &&
      other.signupsPaused == signupsPaused &&
      other.gideonSupported == gideonSupported &&
      other.gideonEnabled == gideonEnabled &&
      other.smsSupported == smsSupported &&
      other.smsCodesEnabled == smsCodesEnabled &&
      other.smsDailyLimit == smsDailyLimit &&
      other.evidenceLimitsSupported == evidenceLimitsSupported &&
      other.maxReportPhotos == maxReportPhotos &&
      other.maxPhotoSizeMb == maxPhotoSizeMb &&
      other.supportContactSupported == supportContactSupported &&
      other.supportEmail == supportEmail &&
      other.supportPhone == supportPhone;

  @override
  int get hashCode => Object.hash(
    maintenanceMode,
    sessionTimeout,
    auditLogging,
    publicStatusPage,
    allowNewAccountCreation,
    maintenanceSupported,
    maintenanceMessage,
    maintenanceWindowSupported,
    maintenanceWindowStart,
    maintenanceWindowEnd,
    reportsPausedSupported,
    reportsPaused,
    reportsPausedMessage,
    minAppVersionSupported,
    minAppVersion,
    announcementSupported,
    announcementMessage,
    sendAnnouncementPush,
    signupsPausedSupported,
    Object.hash(
      signupsPaused,
      gideonSupported,
      gideonEnabled,
      smsSupported,
      smsCodesEnabled,
      smsDailyLimit,
      evidenceLimitsSupported,
      maxReportPhotos,
      maxPhotoSizeMb,
      supportContactSupported,
      supportEmail,
      supportPhone,
    ),
  );
}

/// Explicit sample fixture for isolated tests and previews. It is never a
/// production directory fallback.
SystemSettingsData mockSystemSettings() {
  return const SystemSettingsData(
    maintenanceMode: false,
    sessionTimeout: '30 minutes',
    auditLogging: true,
    publicStatusPage: true,
    allowNewAccountCreation: true,
  );
}
