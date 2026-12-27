/// Civic Glass Design System — Iconography Tokens.
///
/// Source: CivicVoice Design System Requirements §19.5 (Iconography System).
///
/// Rules enforced by these tokens (see source §19.5):
/// - Lucide is the only approved icon library; mixing icon libraries is
///   prohibited, so every icon in the app must be sourced from [AppIcons].
/// - Icons must always support the associated action or meaning and must not
///   be the sole indicator of meaning — pair with a label where clarity is
///   required (see §19.19 Accessibility Rules).
/// - Use [AppIconSize] for sizing; arbitrary icon sizes are prohibited.
library;

import 'package:flutter/widgets.dart';

/// Recommended icon sizes, in logical pixels — §19.5 "Recommended Icon Sizes".
abstract final class AppIconSize {
  const AppIconSize._();

  static const double sm = 16;
  static const double md = 20;
  static const double standard = 24;
  static const double lg = 32;
  static const double xl = 48;
}

/// Semantic Lucide icon tokens. Reference these by intent (e.g.
/// `AppIcons.reportSubmitted`) rather than writing an [IconData] in
/// feature code — this keeps the icon vocabulary centralized and swappable
/// from one place.
///
/// The Lucide font is bundled in `assets/fonts/Lucide.ttf`, not taken from the
/// `lucide_icons_flutter` package: that package also ships six other weights
/// the app never uses, and a build can't drop them (1.2 MB in every download).
/// Release builds keep only the icons named here. To add one, take its code
/// point from the font (lucide_icons_flutter 3.1.15, `assets/info.json`).
abstract final class AppIcons {
  const AppIcons._();

  static const String _lucide = 'Lucide';

  // Navigation & chrome.
  static const IconData home = IconData(0xe0f5, fontFamily: _lucide); // house
  static const IconData dashboard = IconData(
    0xe1c1,
    fontFamily: _lucide,
  ); // layout-dashboard
  static const IconData inbox = IconData(0xe0f7, fontFamily: _lucide); // inbox
  static const IconData menu = IconData(0xe115, fontFamily: _lucide); // menu
  static const IconData back = IconData(
    0xe048,
    fontFamily: _lucide,
  ); // arrow-left
  static const IconData close = IconData(0xe1b2, fontFamily: _lucide); // x
  static const IconData search = IconData(
    0xe151,
    fontFamily: _lucide,
  ); // search
  static const IconData recentSearch = IconData(
    0xe1f5,
    fontFamily: _lucide,
  ); // history
  static const IconData filter = IconData(
    0xe29a,
    fontFamily: _lucide,
  ); // sliders-horizontal
  static const IconData chevronDown = IconData(
    0xe06d,
    fontFamily: _lucide,
  ); // chevron-down
  static const IconData chevronUp = IconData(
    0xe070,
    fontFamily: _lucide,
  ); // chevron-up
  static const IconData chevronRight = IconData(
    0xe06f,
    fontFamily: _lucide,
  ); // chevron-right
  static const IconData notifications = IconData(
    0xe059,
    fontFamily: _lucide,
  ); // bell
  static const IconData notificationsActive = IconData(
    0xe224,
    fontFamily: _lucide,
  ); // bell-ring
  static const IconData notificationsOff = IconData(
    0xe05a,
    fontFamily: _lucide,
  ); // bell-off
  static const IconData profile = IconData(0xe19f, fontFamily: _lucide); // user
  static const IconData settings = IconData(
    0xe154,
    fontFamily: _lucide,
  ); // settings
  static const IconData sun = IconData(0xe178, fontFamily: _lucide); // sun
  static const IconData moon = IconData(0xe11e, fontFamily: _lucide); // moon
  static const IconData systemTheme = IconData(
    0xe11d,
    fontFamily: _lucide,
  ); // monitor
  static const IconData logOut = IconData(
    0xe10e,
    fontFamily: _lucide,
  ); // log-out

  // Common actions.
  static const IconData add = IconData(0xe13d, fontFamily: _lucide); // plus
  static const IconData edit = IconData(0xe1f9, fontFamily: _lucide); // pencil
  static const IconData delete = IconData(
    0xe18e,
    fontFamily: _lucide,
  ); // trash-2
  static const IconData camera = IconData(
    0xe064,
    fontFamily: _lucide,
  ); // camera
  static const IconData category = IconData(0xe17f, fontFamily: _lucide); // tag
  static const IconData upload = IconData(
    0xe19e,
    fontFamily: _lucide,
  ); // upload
  static const IconData download = IconData(
    0xe0b2,
    fontFamily: _lucide,
  ); // download
  static const IconData copy = IconData(0xe09e, fontFamily: _lucide); // copy
  static const IconData share = IconData(
    0xe156,
    fontFamily: _lucide,
  ); // share-2
  static const IconData location = IconData(
    0xe111,
    fontFamily: _lucide,
  ); // map-pin
  static const IconData myLocation = IconData(
    0xe0ac,
    fontFamily: _lucide,
  ); // crosshair
  static const IconData calendar = IconData(
    0xe063,
    fontFamily: _lucide,
  ); // calendar
  static const IconData refresh = IconData(
    0xe145,
    fontFamily: _lucide,
  ); // refresh-cw
  static const IconData verify = IconData(
    0xe241,
    fontFamily: _lucide,
  ); // badge-check

  // Report status — pair with the matching [AppColors] status color and a
  // text label; color/icon alone must never carry meaning (§19.3 Rule 3).
  static const IconData statusSubmitted = IconData(
    0xe4f2,
    fontFamily: _lucide,
  ); // send-horizontal
  static const IconData statusUnderReview = IconData(
    0xe0cb,
    fontFamily: _lucide,
  ); // file-search
  static const IconData statusAssigned = IconData(
    0xe1a0,
    fontFamily: _lucide,
  ); // user-check
  static const IconData statusInProgress = IconData(
    0xe0ee,
    fontFamily: _lucide,
  ); // hard-hat
  static const IconData statusPendingApproval = IconData(
    0xe219,
    fontFamily: _lucide,
  ); // clipboard-check
  static const IconData statusResolved = IconData(
    0xe07c,
    fontFamily: _lucide,
  ); // circle-check-big
  static const IconData statusRejected = IconData(
    0xe084,
    fontFamily: _lucide,
  ); // circle-x
  static const IconData statusSentBack = IconData(
    0xe2a1,
    fontFamily: _lucide,
  ); // undo-2

  // Feedback & notification types — §19.17.
  static const IconData success = IconData(
    0xe226,
    fontFamily: _lucide,
  ); // circle-check
  static const IconData sent = IconData(0xe06c, fontFamily: _lucide); // check
  static const IconData warning = IconData(
    0xe193,
    fontFamily: _lucide,
  ); // triangle-alert
  static const IconData error = IconData(
    0xe077,
    fontFamily: _lucide,
  ); // circle-alert
  static const IconData info = IconData(0xe0f9, fontFamily: _lucide); // info
  static const IconData help = IconData(0xe101, fontFamily: _lucide); // life-buoy
  static const IconData reportsPaused = IconData(
    0xe07f,
    fontFamily: _lucide,
  ); // circle-pause
  static const IconData appUpdate = IconData(
    0xe07b,
    fontFamily: _lucide,
  ); // circle-arrow-up
  static const IconData announcement = IconData(
    0xe235,
    fontFamily: _lucide,
  ); // megaphone

  // State system — §19.18.
  static const IconData empty = IconData(0xe0f7, fontFamily: _lucide); // inbox
  static const IconData offline = IconData(
    0xe1af,
    fontFamily: _lucide,
  ); // wifi-off
  static const IconData uploadFailed = IconData(
    0xe08d,
    fontFamily: _lucide,
  ); // cloud-off
  static const IconData imageUnavailable = IconData(
    0xe1c0,
    fontFamily: _lucide,
  ); // image-off
  static const IconData permissionDenied = IconData(
    0xe10b,
    fontFamily: _lucide,
  ); // lock

  // Forms & auth.
  static const IconData email = IconData(0xe10f, fontFamily: _lucide); // mail
  static const IconData sms = IconData(
    0xe575,
    fontFamily: _lucide,
  ); // message-square-text
  static const IconData password = IconData(
    0xe10b,
    fontFamily: _lucide,
  ); // lock
  static const IconData phone = IconData(0xe133, fontFamily: _lucide); // phone
  static const IconData bug = IconData(0xe20c, fontFamily: _lucide); // bug
  static const IconData externalLink = IconData(
    0xe0b9,
    fontFamily: _lucide,
  ); // external-link
  static const IconData thanks = IconData(
    0xe2d7,
    fontFamily: _lucide,
  ); // heart-handshake
  static const IconData visibilityOn = IconData(
    0xe0ba,
    fontFamily: _lucide,
  ); // eye
  static const IconData visibilityOff = IconData(
    0xe0bb,
    fontFamily: _lucide,
  ); // eye-off
  static const IconData idCard = IconData(
    0xe617,
    fontFamily: _lucide,
  ); // id-card
  static const IconData biometricLock = IconData(
    0xe2cb,
    fontFamily: _lucide,
  ); // fingerprint-pattern
  static const IconData haptics = IconData(
    0xe223,
    fontFamily: _lucide,
  ); // vibrate

  // Role & module iconography (Screen Specifications Standard role prefixes).
  static const IconData citizen = IconData(0xe19f, fontFamily: _lucide); // user
  static const IconData municipalOfficer = IconData(
    0xe290,
    fontFamily: _lucide,
  ); // building-2
  static const IconData maintenanceTeam = IconData(
    0xe1b1,
    fontFamily: _lucide,
  ); // wrench
  static const IconData ministrySupervisor = IconData(
    0xe23a,
    fontFamily: _lucide,
  ); // landmark
  static const IconData systemAdministrator = IconData(
    0xe1ff,
    fontFamily: _lucide,
  ); // shield-check
  static const IconData team = IconData(0xe1a4, fontFamily: _lucide); // users
  static const IconData teamLead = IconData(
    0xe1d6,
    fontFamily: _lucide,
  ); // crown

  /// A municipal or district assembly: a local place, not a head office.
  /// `mapPinHouse` keeps it apart from [ministrySupervisor]'s `landmark`
  /// (national government) without the corporate read of `building2`.
  static const IconData municipality = IconData(
    0xe61c,
    fontFamily: _lucide,
  ); // map-pin-house

  // Content & reporting.
  static const IconData report = IconData(
    0xe0cc,
    fontFamily: _lucide,
  ); // file-text
  static const IconData reportVerified = IconData(
    0xe0c2,
    fontFamily: _lucide,
  ); // file-check-2
  static const IconData task = IconData(
    0xe086,
    fontFamily: _lucide,
  ); // clipboard-list
  static const IconData analytics = IconData(
    0xe2a3,
    fontFamily: _lucide,
  ); // bar-chart-3
  static const IconData badgeVerified = IconData(
    0xe241,
    fontFamily: _lucide,
  ); // badge-check
  static const IconData criticalAlert = IconData(
    0xe127,
    fontFamily: _lucide,
  ); // octagon-alert
  static const IconData navigate = IconData(
    0xe123,
    fontFamily: _lucide,
  ); // navigation
  static const IconData map = IconData(0xe110, fontFamily: _lucide); // map
  static const IconData pinned = IconData(
    0xe53d,
    fontFamily: _lucide,
  ); // map-pinned

  /// Location is off or blocked (Near you on Citizen Home).
  static const IconData locationOff = IconData(
    0xe2a6,
    fontFamily: _lucide,
  ); // map-pin-off
  static const IconData rating = IconData(0xe176, fontFamily: _lucide); // star
  static const IconData eta = IconData(0xe087, fontFamily: _lucide); // clock
  static const IconData more = IconData(
    0xe0b7,
    fontFamily: _lucide,
  ); // ellipsis-vertical
  static const IconData sync = IconData(
    0xe144,
    fontFamily: _lucide,
  ); // refresh-ccw
  static const IconData chartBreakdown = IconData(
    0xe06b,
    fontFamily: _lucide,
  ); // chart-pie
  static const IconData trendUp = IconData(
    0xe191,
    fontFamily: _lucide,
  ); // trending-up

  /// A document containing a small bar chart — "there's no report data to
  /// summarize yet", distinct from [empty] (a plain inbox, used for "no
  /// items in this list") since an analytics screen's empty state is about
  /// missing aggregate data, not a missing list.
  static const IconData noDataFile = IconData(
    0xe312,
    fontFamily: _lucide,
  ); // file-bar-chart

  /// A magnifying glass with an X — "your current filters exclude
  /// everything", distinct from [empty]/[noDataFile] (no data exists at
  /// all) since here the data exists but the active filter combination
  /// doesn't match any of it.
  static const IconData noFilterMatch = IconData(
    0xe4ad,
    fontFamily: _lucide,
  ); // search-x

  static const IconData responseTime = IconData(
    0xe1e0,
    fontFamily: _lucide,
  ); // timer
  static const IconData resolutionGauge = IconData(
    0xe4e1,
    fontFamily: _lucide,
  ); // gauge-circle
  static const IconData achievement = IconData(
    0xe373,
    fontFamily: _lucide,
  ); // trophy
  static const IconData insight = IconData(
    0xe1c2,
    fontFamily: _lucide,
  ); // lightbulb
  /// Gideon, the AI helper, everywhere it speaks.
  static const IconData gideon = IconData(
    0xe412,
    fontFamily: _lucide,
  ); // sparkles

  /// Filled in by the automatic rules.
  static const IconData autoDetected = IconData(
    0xe1d0,
    fontFamily: _lucide,
  ); // list-checks
  static const IconData check = IconData(0xe06c, fontFamily: _lucide); // check
  static const IconData pace = IconData(0xe1b4, fontFamily: _lucide); // zap
  static const IconData focusArea = IconData(
    0xe180,
    fontFamily: _lucide,
  ); // target
  static const IconData security = IconData(
    0xe10b,
    fontFamily: _lucide,
  ); // lock
  static const IconData language = IconData(
    0xe0fe,
    fontFamily: _lucide,
  ); // languages
  static const IconData save = IconData(0xe14d, fontFamily: _lucide); // save

  // System Administrator module.
  static const IconData shield = IconData(
    0xe158,
    fontFamily: _lucide,
  ); // shield
  static const IconData shieldAlert = IconData(
    0xe1fe,
    fontFamily: _lucide,
  ); // shield-alert
  static const IconData activityPulse = IconData(
    0xe038,
    fontFamily: _lucide,
  ); // activity
  static const IconData roleManagement = IconData(
    0xe342,
    fontFamily: _lucide,
  ); // user-cog
  static const IconData activityLog = IconData(
    0xe1f5,
    fontFamily: _lucide,
  ); // history
  static const IconData cloud = IconData(0xe088, fontFamily: _lucide); // cloud
  static const IconData database = IconData(
    0xe0ad,
    fontFamily: _lucide,
  ); // database
  static const IconData globe = IconData(0xe0e8, fontFamily: _lucide); // globe
}
