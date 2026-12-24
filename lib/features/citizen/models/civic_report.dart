import '../../../models/region.dart';
import '../../../models/report_status.dart';

export '../../../models/report_status.dart';

class CivicReport {
  const CivicReport({
    this.id = '',
    this.referenceNumber = '',
    required this.title,
    this.description = '',
    this.category = '',
    required this.location,
    this.community = '',
    this.latitude,
    this.longitude,
    this.region,
    this.assembly,
    this.photoCount = 0,
    this.photoPaths = const <String>[],
    this.submittedAt,
    this.rejectionReason,
    this.rejectedAt,
    required this.timeLabel,
    required this.status,
    this.hasMunicipalCoverage,
    this.reviewedAt,
    this.assignedAt,
    this.startedAt,
    this.progressNotes,
    this.completionSubmittedAt,
    this.approvedAt,
    this.sendBackReason,
    this.sendBackCount = 0,
    this.lastCompletionPhotoCount,
    this.progressPercent,
    this.resolutionNotes,
    this.resolutionPhotoUrls = const <String>[],
    this.updatedAt,
    this.duplicateOfId,
    this.combinedInto,
    this.canShare = false,
  });

  final String id;
  final String referenceNumber;
  final String title;
  final String description;
  final String category;
  final String location;
  final String community;
  final double? latitude;
  final double? longitude;

  /// The region this report was filed in, derived from reverse-geocoding
  /// the report's location — determines which municipal/district/
  /// metropolitan assembly it should route to. Null if the geocoder
  /// couldn't resolve a recognized region.
  final Region? region;
  final String? assembly;
  final int photoCount;

  /// Local file paths for the photos attached to this report. There's no
  /// backend upload yet, so these point at on-device files rather than
  /// remote URLs — [photoCount] should always equal `photoPaths.length`.
  final List<String> photoPaths;
  final DateTime? submittedAt;
  final String? rejectionReason;
  final DateTime? rejectedAt;
  final DateTime? reviewedAt;
  final DateTime? assignedAt;
  final DateTime? startedAt;
  final String? progressNotes;
  final DateTime? completionSubmittedAt;
  final DateTime? approvedAt;
  final String? sendBackReason;
  final int sendBackCount;

  /// How many of the last [resolutionPhotoUrls] came with the newest
  /// completion. Null for one sent before the API recorded it.
  final int? lastCompletionPhotoCount;

  /// How much of the work the team has recorded, 0 to 100.
  final int? progressPercent;

  /// What the team sent in when it finished.
  final String? resolutionNotes;
  final List<String> resolutionPhotoUrls;
  final DateTime? updatedAt;

  /// Set when an officer combined this report into the original it repeats
  /// (API #20). It is closed as a duplicate but never shown as rejected.
  final String? duplicateOfId;

  /// The original this reporter now follows, when the API sent it (report
  /// detail only). Carries nothing about who filed it.
  final CombinedOriginal? combinedInto;

  /// The server's rule: only once an officer has started the review.
  final bool canShare;

  bool get isCombined => duplicateOfId != null || combinedInto != null;

  /// "Combined" for a report closed as a duplicate, never "Rejected".
  String get statusLabel =>
      isCombined && status == ReportStatus.rejected ? 'Combined' : status.label;

  final String timeLabel;
  final ReportStatus status;

  /// Whether the report's region/assembly currently has an active Municipal
  /// Officer covering it — null means region/assembly hasn't been resolved
  /// yet. Computed fresh by the backend on every read (see reports.js's
  /// coverageForPairs), so it naturally flips to true the moment an officer
  /// is provisioned for a previously-uncovered area, with no migration or
  /// stored flag needed on this end.
  final bool? hasMunicipalCoverage;

  factory CivicReport.fromMap(Map<String, Object?> map) {
    final statusName = map['status'] as String?;
    final submittedAtValue = map['submittedAt'] as String?;

    return CivicReport(
      id: map['id'] as String? ?? '',
      referenceNumber: map['referenceNumber'] as String? ?? '',
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      category: map['category'] as String? ?? '',
      location: map['location'] as String? ?? '',
      community: map['community'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      region: _regionFromName(map['region'] as String?),
      assembly: map['assembly'] as String?,
      photoCount: (map['photoCount'] as num?)?.toInt() ?? 0,
      photoPaths:
          (map['photoPaths'] as List<Object?>?)?.cast<String>() ??
          const <String>[],
      submittedAt: submittedAtValue == null
          ? null
          : DateTime.tryParse(submittedAtValue),
      rejectionReason: map['rejectionReason'] as String?,
      rejectedAt: DateTime.tryParse(map['rejectedAt'] as String? ?? ''),
      timeLabel: map['timeLabel'] as String? ?? '',
      status: ReportStatus.values.firstWhere(
        (status) => status.name == statusName,
        orElse: () => ReportStatus.submitted,
      ),
      reviewedAt: DateTime.tryParse(map['reviewedAt'] as String? ?? ''),
      assignedAt: DateTime.tryParse(map['assignedAt'] as String? ?? ''),
      startedAt: DateTime.tryParse(map['startedAt'] as String? ?? ''),
      progressNotes: map['progressNotes'] as String?,
      completionSubmittedAt: DateTime.tryParse(
        map['completionSubmittedAt'] as String? ?? '',
      ),
      approvedAt: DateTime.tryParse(map['approvedAt'] as String? ?? ''),
      sendBackReason: map['sendBackReason'] as String?,
      sendBackCount: (map['sendBackCount'] as num?)?.toInt() ?? 0,
      lastCompletionPhotoCount: (map['lastCompletionPhotoCount'] as num?)
          ?.toInt(),
      progressPercent: (map['progressPercent'] as num?)?.toInt(),
      resolutionNotes: map['resolutionNotes'] as String?,
      resolutionPhotoUrls:
          (map['resolutionPhotoUrls'] as List<Object?>?)?.cast<String>() ??
          const <String>[],
      updatedAt: DateTime.tryParse(map['updatedAt'] as String? ?? ''),
      hasMunicipalCoverage: map['hasMunicipalCoverage'] as bool?,
      duplicateOfId: map['duplicateOfId'] as String?,
      combinedInto: CombinedOriginal.fromApi(map['combinedInto']),
      canShare: map['canShare'] == true,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'referenceNumber': referenceNumber,
      'title': title,
      'description': description,
      'category': category,
      'location': location,
      'community': community,
      'latitude': latitude,
      'longitude': longitude,
      'region': region?.name,
      'assembly': assembly,
      'photoCount': photoCount,
      'photoPaths': photoPaths,
      'submittedAt': submittedAt?.toIso8601String(),
      'rejectionReason': rejectionReason,
      'rejectedAt': rejectedAt?.toIso8601String(),
      'timeLabel': timeLabel,
      'status': status.name,
      'reviewedAt': reviewedAt?.toIso8601String(),
      'assignedAt': assignedAt?.toIso8601String(),
      'startedAt': startedAt?.toIso8601String(),
      'progressNotes': progressNotes,
      'completionSubmittedAt': completionSubmittedAt?.toIso8601String(),
      'approvedAt': approvedAt?.toIso8601String(),
      'sendBackReason': sendBackReason,
      'sendBackCount': sendBackCount,
      'lastCompletionPhotoCount': lastCompletionPhotoCount,
      'progressPercent': progressPercent,
      'resolutionNotes': resolutionNotes,
      'resolutionPhotoUrls': resolutionPhotoUrls,
      'updatedAt': updatedAt?.toIso8601String(),
      'hasMunicipalCoverage': hasMunicipalCoverage,
      'duplicateOfId': duplicateOfId,
      'combinedInto': combinedInto?.toMap(),
      'canShare': canShare,
    };
  }

  CivicReport copyWith({
    String? id,
    String? referenceNumber,
    String? title,
    String? description,
    String? category,
    String? location,
    String? community,
    double? latitude,
    double? longitude,
    Region? region,
    String? assembly,
    int? photoCount,
    List<String>? photoPaths,
    DateTime? submittedAt,
    String? rejectionReason,
    DateTime? rejectedAt,
    String? timeLabel,
    ReportStatus? status,
    bool? hasMunicipalCoverage,
  }) {
    return CivicReport(
      id: id ?? this.id,
      referenceNumber: referenceNumber ?? this.referenceNumber,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      location: location ?? this.location,
      community: community ?? this.community,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      region: region ?? this.region,
      assembly: assembly ?? this.assembly,
      photoCount: photoCount ?? this.photoCount,
      photoPaths: photoPaths ?? this.photoPaths,
      submittedAt: submittedAt ?? this.submittedAt,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      rejectedAt: rejectedAt ?? this.rejectedAt,
      timeLabel: timeLabel ?? this.timeLabel,
      status: status ?? this.status,
      reviewedAt: reviewedAt,
      assignedAt: assignedAt,
      startedAt: startedAt,
      progressNotes: progressNotes,
      completionSubmittedAt: completionSubmittedAt,
      approvedAt: approvedAt,
      sendBackReason: sendBackReason,
      sendBackCount: sendBackCount,
      lastCompletionPhotoCount: lastCompletionPhotoCount,
      progressPercent: progressPercent,
      resolutionNotes: resolutionNotes,
      resolutionPhotoUrls: resolutionPhotoUrls,
      updatedAt: updatedAt,
      hasMunicipalCoverage: hasMunicipalCoverage ?? this.hasMunicipalCoverage,
      duplicateOfId: duplicateOfId,
      combinedInto: combinedInto,
      canShare: canShare,
    );
  }
}

/// The report a combined report now follows: reference, status and progress.
class CombinedOriginal {
  const CombinedOriginal({
    required this.id,
    required this.referenceNumber,
    required this.status,
    this.progressPercent,
    this.history = const [],
  });

  final String id;
  final String referenceNumber;
  final ReportStatus status;
  final int? progressPercent;

  /// The original's steps as the API sent them. The reporter can't open the
  /// original itself, so this is the only place they come from.
  final List<Object?> history;

  static CombinedOriginal? fromApi(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'],
        reference = raw['publicReference'] ?? raw['referenceNumber'];
    final status = raw['status'];
    if (id is! String ||
        id.isEmpty ||
        reference is! String ||
        reference.isEmpty ||
        status is! String) {
      return null;
    }
    final progress = raw['progressPercent'];
    final ReportStatus parsed;
    try {
      parsed = ReportStatus.fromApi(status);
    } on FormatException {
      return null;
    }
    return CombinedOriginal(
      id: id,
      referenceNumber: reference,
      status: parsed,
      progressPercent: progress is int && progress >= 0 && progress <= 100
          ? progress
          : null,
      history: raw['history'] is List ? raw['history'] as List : const [],
    );
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'publicReference': referenceNumber,
    'status': status.apiValue,
    'progressPercent': progressPercent,
    'history': history,
  };
}

Region? _regionFromName(String? name) {
  if (name == null) return null;
  for (final region in Region.values) {
    if (region.name == name) return region;
  }
  return null;
}
