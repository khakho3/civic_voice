import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/assembly.dart';
import '../../../models/ghana_assemblies_data.dart';
import '../../../models/region.dart';

/// The kind of event — distinct from [ActivitySeverity] (how urgent it is) and the
/// free-text [ActivityItem.tag] (a more specific descriptive label, e.g.
/// "Security"/"Infrastructure").
enum ActivityCategory { systemUpdate, userModification }

/// The time window selected in the activity feed.
enum ActivityTimeRange {
  allTime('All time', null),
  last24Hours('24 hours', Duration(hours: 24)),
  last7Days('7 days', Duration(days: 7)),
  last30Days('30 days', Duration(days: 30));

  const ActivityTimeRange(this.label, this.window);

  final String label;

  /// The words on an applied-filter chip, e.g. "Last 7 days".
  String get appliedLabel => window == null ? label : 'Last $label';

  /// Null for [allTime] — nothing is excluded by age.
  final Duration? window;
}

/// How urgent an event is — also drives its icon and tint, the same
/// "one enum, several derived visuals" shape as [AdminUserStatus].
enum ActivitySeverity {
  critical('Critical', AppColors.error, AppIcons.shieldAlert),
  standard('Standard', AppColors.statusResolved, AppIcons.filter),
  info('Info', AppColors.primary, AppIcons.cloud),
  alert('Alert', AppColors.warning, AppIcons.password);

  const ActivitySeverity(this.label, this.color, this.icon);

  final String label;
  final Color color;
  final IconData icon;
}

/// One row in the "Recent Activity" audit feed.
class ActivityItem {
  const ActivityItem({
    this.id,
    required this.title,
    required this.description,
    required this.timestamp,
    required this.severity,
    required this.category,
    required this.tag,
    this.assembly,
    this.actorName,
    this.actorRole,
  });

  final String? id;

  /// Who did it, when the server knows: their name and role (ADMIN,
  /// MUNICIPAL, MAINTENANCE, MINISTRY or CITIZEN). Null for system events.
  final String? actorName, actorRole;

  final String title;
  final String description;
  final DateTime timestamp;
  final ActivitySeverity severity;
  final ActivityCategory category;

  /// A more specific descriptive label than [category] — e.g. "Security",
  /// "Infrastructure", "Maintenance", "Access Management". Informational
  /// only.
  final String tag;

  /// Null for platform-wide events (a policy update, a scheduled backup —
  /// nothing tied to any one jurisdiction). Set for events that happened
  /// within a specific assembly's jurisdiction — an account provisioned
  /// there, a citizen registering from there — which is what
  /// [AdminSession.visibleActivity] scopes an assembly Admin's feed down
  /// to: their own [assembly], never the platform-wide events a null
  /// value represents (those stay Super Admin-only, same as the health
  /// stats above the feed).
  final Assembly? assembly;

  factory ActivityItem.fromApi(Map<String, dynamic> json) {
    final regionName = json['region'] as String?;
    final region = Region.values.cast<Region?>().firstWhere(
      (item) => item?.name == regionName,
      orElse: () => null,
    );
    final assemblyName = json['assembly'] as String?;
    Assembly? assembly;
    if (region != null && assemblyName != null) {
      assembly = ghanaAssemblies[region]?.cast<Assembly?>().firstWhere(
        (item) => item?.name == assemblyName,
        orElse: () => null,
      );
    }
    final timestamp = DateTime.tryParse(json['createdAt'] as String? ?? '');
    if (timestamp == null) {
      throw const FormatException('Audit activity is missing a timestamp');
    }
    return ActivityItem(
      id: json['id'] as String?,
      title: json['title'] as String? ?? 'System activity',
      description: json['description'] as String? ?? '',
      timestamp: timestamp.toLocal(),
      severity: switch (json['severity']) {
        'CRITICAL' => ActivitySeverity.critical,
        'ALERT' => ActivitySeverity.alert,
        'STANDARD' => ActivitySeverity.standard,
        _ => ActivitySeverity.info,
      },
      category: json['category'] == 'SYSTEM_UPDATE'
          ? ActivityCategory.systemUpdate
          : ActivityCategory.userModification,
      tag: json['tag'] as String? ?? 'Administration',
      assembly: assembly,
      actorName: switch (json['actorName']) {
        final String name when name.trim().isNotEmpty => name.trim(),
        _ => null,
      },
      actorRole: json['actorRole'] is String
          ? json['actorRole'] as String
          : null,
    );
  }
}

/// Live system-health readings at the top of the screen — API reachability,
/// database latency, uptime. Distinct from the audit feed below it: these
/// are infrastructure signals a Super Admin checks at a glance, not
/// counts derived from [ActivityItem]s. Moved here from ADM-001 Admin
/// Dashboard. The dashboard keeps only the compact online/offline badge;
/// detailed latency and uptime belong on this system-level screen and remain
/// restricted to Super Admins.
class SystemHealthStats {
  const SystemHealthStats({
    required this.apiOnline,
    required this.dbLatencyMs,
    required this.databaseOnline,
    required this.uptimeSeconds,
    this.checkedAt,
  });

  final bool apiOnline;
  final int dbLatencyMs;
  final bool databaseOnline;
  final int uptimeSeconds;
  final DateTime? checkedAt;

  String get uptimeLabel {
    final days = uptimeSeconds ~/ Duration.secondsPerDay;
    final hours =
        (uptimeSeconds % Duration.secondsPerDay) ~/ Duration.secondsPerHour;
    final minutes =
        (uptimeSeconds % Duration.secondsPerHour) ~/ Duration.secondsPerMinute;
    if (days > 0) return '${days}d ${hours}h';
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }

  factory SystemHealthStats.fromApi(Map<String, dynamic> json) {
    final apiOnline = json['apiOnline'];
    final databaseOnline = json['databaseOnline'];
    final dbLatency = json['dbLatencyMs'];
    final uptime = json['uptimeSeconds'];
    final checkedAtValue = json['checkedAt'];
    final checkedAt = checkedAtValue is String
        ? DateTime.tryParse(checkedAtValue)
        : null;
    if (apiOnline is! bool ||
        databaseOnline is! bool ||
        dbLatency is! num ||
        dbLatency < 0 ||
        uptime is! num ||
        uptime < 0 ||
        checkedAt == null) {
      throw const FormatException('Health response is incomplete');
    }
    return SystemHealthStats(
      apiOnline: apiOnline,
      databaseOnline: databaseOnline,
      dbLatencyMs: dbLatency.round(),
      uptimeSeconds: uptime.round(),
      checkedAt: checkedAt.toLocal(),
    );
  }
}

/// Explicit sample fixture for isolated tests and previews. Production callers
/// must obtain health readings from the authorized directory contract.
SystemHealthStats mockSystemHealthStats() {
  return const SystemHealthStats(
    apiOnline: true,
    dbLatencyMs: 42,
    databaseOnline: true,
    uptimeSeconds: 367200,
  );
}

/// Explicit sample fixture for isolated tests. It is not production fallback
/// content; its generated timestamps deliberately stay inside this test-only
/// helper rather than being inferred from an incomplete server record.
List<ActivityItem> mockActivityItems() {
  final now = DateTime.now();
  return [
    ActivityItem(
      title: 'Unauthorized Login Attempt',
      description:
          'Multiple failed authentication rounds were blocked by system '
          'policy.',
      timestamp: now.subtract(const Duration(hours: 2)),
      severity: ActivitySeverity.critical,
      category: ActivityCategory.userModification,
      tag: 'Security',
    ),
    ActivityItem(
      title: 'System Policy Update',
      description:
          'Approved access-control policy changes were published to the '
          'production environment.',
      timestamp: now.subtract(const Duration(hours: 3, minutes: 25)),
      severity: ActivitySeverity.standard,
      category: ActivityCategory.systemUpdate,
      tag: 'Infrastructure',
    ),
    ActivityItem(
      title: 'Automated Backup Complete',
      description:
          'Scheduled platform snapshot completed successfully. Audit '
          'record retained.',
      timestamp: now.subtract(const Duration(hours: 6, minutes: 40)),
      severity: ActivitySeverity.info,
      category: ActivityCategory.systemUpdate,
      tag: 'Maintenance',
    ),
    ActivityItem(
      title: 'Administrative Credential Issued',
      description:
          'An administrator credential was issued following the approved '
          'governance workflow.',
      timestamp: now.subtract(const Duration(days: 1, hours: 4)),
      severity: ActivitySeverity.alert,
      category: ActivityCategory.userModification,
      tag: 'Access Management',
      assembly: assemblyNamed(Region.ashanti, 'Kumasi'),
    ),
    ActivityItem(
      title: 'Citizen Account Registered',
      description:
          'A new citizen account self-registered from Kumasi, Ashanti '
          'Region.',
      timestamp: now.subtract(const Duration(hours: 5, minutes: 10)),
      severity: ActivitySeverity.info,
      category: ActivityCategory.userModification,
      tag: 'Citizen Registration',
      assembly: assemblyNamed(Region.ashanti, 'Kumasi'),
    ),
    ActivityItem(
      title: 'Citizen Account Registered',
      description:
          'A new citizen account self-registered from Accra, Greater Accra '
          'Region.',
      timestamp: now.subtract(const Duration(hours: 9, minutes: 45)),
      severity: ActivitySeverity.info,
      category: ActivityCategory.userModification,
      tag: 'Citizen Registration',
      assembly: assemblyNamed(Region.greaterAccra, 'Accra'),
    ),
  ];
}
