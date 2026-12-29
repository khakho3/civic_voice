import 'package:flutter/foundation.dart';

import '../../../models/assembly.dart';
import '../../../utils/civic_date.dart';
import '../../../models/ghana_assemblies_data.dart';
import '../../../models/region.dart';
import '../../../models/team_availability.dart';

/// What a team is missing before it can take work, worded like the totals.
enum TeamCrewFilter {
  noLead('Without a lead'),
  noMembers('No members yet');

  const TeamCrewFilter(this.label);

  final String label;
}

/// Everything the team list is filtered by, beside the search.
@immutable
class TeamFilters {
  const TeamFilters({this.availability, this.crew, this.region, this.assembly});

  final TeamAvailability? availability;
  final TeamCrewFilter? crew;
  final Region? region;
  final Assembly? assembly;

  int get count => [availability, crew, region, assembly].nonNulls.length;

  bool matches(MaintenanceTeam team) =>
      (availability == null || team.availability == availability) &&
      switch (crew) {
        null => true,
        TeamCrewFilter.noLead => team.leadUserId == null,
        TeamCrewFilter.noMembers => team.memberUserIds.isEmpty,
      } &&
      (region == null || team.region == region) &&
      (assembly == null ||
          (team.assembly.region == assembly!.region &&
              team.assembly.name == assembly!.name));

  TeamFilters withAvailability(TeamAvailability? availability) => TeamFilters(
    availability: availability,
    crew: crew,
    region: region,
    assembly: assembly,
  );

  TeamFilters withCrew(TeamCrewFilter? crew) => TeamFilters(
    availability: availability,
    crew: crew,
    region: region,
    assembly: assembly,
  );

  TeamFilters withPlace(Region? region, Assembly? assembly) => TeamFilters(
    availability: availability,
    crew: crew,
    region: region,
    assembly: assembly,
  );
}

class MaintenanceTeam {
  const MaintenanceTeam({
    required this.teamId,
    required this.name,
    required this.region,
    required this.assembly,
    required this.memberUserIds,
    required this.createdAt,
    this.leadUserId,
    this.leadName,
    this.leadPhone,
    this.availability = TeamAvailability.available,
    this.openJobs = 0,
    this.offDutyUntil,
  });

  final String teamId;
  final String name;
  final Region region;
  final Assembly assembly;
  final List<String> memberUserIds;
  final DateTime createdAt;

  /// Current lead's public account identifier, or null when none is appointed.
  /// Any authorized team member may submit completion evidence; Municipal
  /// confirmation, not lead-only submission, provides the approval gate.
  final String? leadUserId;

  /// Denormalized display fields for [leadUserId] — sourced fresh from the
  /// backend's `lead` object on every fetch (see `MaintenanceTeam.fromApi`),
  /// never derived via a separate directory lookup. Null whenever
  /// [leadUserId] is null.
  final String? leadName;
  final String? leadPhone;

  /// Self-reported by the team lead from Maintenance's own Profile screen
  /// (see `lib/features/maintenance/screens/profile_screen.dart`) — this
  /// is what Municipal's Assign Team actually reads/filters by now,
  /// instead of a fixed-forever mock value.
  final TeamAvailability availability;

  /// Assigned and in-progress jobs, as the server counted them (Busy comes
  /// from these; nobody sets it by hand).
  final int openJobs;

  /// When an Off duty set by the lead ends by itself; null means until the
  /// lead turns it back.
  final DateTime? offDutyUntil;

  /// The badge text: "Busy · 3 open jobs", "Off duty until Tue, Dec 22".
  String get availabilityLabel => switch (availability) {
    TeamAvailability.busy when openJobs > 0 =>
      'Busy · $openJobs open ${openJobs == 1 ? 'job' : 'jobs'}',
    TeamAvailability.offDuty when offDutyUntil != null =>
      'Off duty until ${formatCivicDate(offDutyUntil!.toLocal())}',
    _ => availability.label,
  };

  factory MaintenanceTeam.fromApi(Map<String, dynamic> json) {
    final region = Region.values.firstWhere(
      (item) => item.name == json['region'],
    );
    final assembly = assemblyNamed(region, json['assembly'] as String);
    final availability = switch (json['availability']) {
      'BUSY' => TeamAvailability.busy,
      'OFF_DUTY' => TeamAvailability.offDuty,
      _ => TeamAvailability.available,
    };
    return MaintenanceTeam(
      teamId: json['id'] as String,
      name: json['name'] as String,
      region: region,
      assembly: assembly,
      memberUserIds:
          (json['memberUserIds'] as List?)?.whereType<String>().toList() ??
          (json['members'] as List? ?? const <dynamic>[])
              .whereType<Map<String, dynamic>>()
              .map((member) => member['publicId'] as String)
              .toList(),
      leadUserId: json['leadUserId'] as String?,
      leadName: (json['lead'] as Map<String, dynamic>?)?['fullName'] as String?,
      leadPhone: (json['lead'] as Map<String, dynamic>?)?['phone'] as String?,
      availability: availability,
      openJobs: json['openJobs'] is int ? json['openJobs'] as int : 0,
      offDutyUntil: DateTime.tryParse(json['offDutyUntil'] as String? ?? ''),
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  static const _unset = Object();

  /// [leadUserId] takes `_unset` (via the default) to mean "leave
  /// unchanged" — pass an explicit `null` to actually clear the lead,
  /// rather than `null` being indistinguishable from "not passed" the way
  /// a plain nullable parameter would make it.
  MaintenanceTeam copyWith({
    String? name,
    Assembly? assembly,
    List<String>? memberUserIds,
    Object? leadUserId = _unset,
    TeamAvailability? availability,
  }) {
    final nextAssembly = assembly ?? this.assembly;
    return MaintenanceTeam(
      teamId: teamId,
      name: name ?? this.name,
      region: nextAssembly.region,
      assembly: nextAssembly,
      memberUserIds: memberUserIds ?? this.memberUserIds,
      createdAt: createdAt,
      leadUserId: identical(leadUserId, _unset)
          ? this.leadUserId
          : leadUserId as String?,
      // leadName/leadPhone are only ever sourced fresh from a real fetch
      // (see fromApi) — if the lead is changing here, stale contact info
      // pointing at the old lead would be worse than none, so clear it
      // until the next refresh re-populates it for real.
      leadName: identical(leadUserId, _unset) ? leadName : null,
      leadPhone: identical(leadUserId, _unset) ? leadPhone : null,
      availability: availability ?? this.availability,
      openJobs: openJobs,
      offDutyUntil: offDutyUntil,
    );
  }

  bool matchesSearch(String query) {
    if (query.trim().isEmpty) return true;
    final normalized = query.trim().toLowerCase();
    return name.toLowerCase().contains(normalized) ||
        assembly.fullName.toLowerCase().contains(normalized) ||
        region.label.toLowerCase().contains(normalized);
  }
}

List<MaintenanceTeam> mockMaintenanceTeams() {
  return [
    MaintenanceTeam(
      teamId: 'TEAM-0001',
      name: 'Kumasi Central Crew',
      region: Region.ashanti,
      assembly: assemblyNamed(Region.ashanti, 'Kumasi'),
      memberUserIds: const ['MNT-000004', 'MNT-000010'],
      createdAt: DateTime(2025, 7, 4),
      leadUserId: 'MNT-000004',
      leadName: 'Yaw Asare',
      leadPhone: '+233 27 777 8888',
    ),
  ];
}
