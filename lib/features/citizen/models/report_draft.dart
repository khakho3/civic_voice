import '../../../models/region.dart';

/// The four Create Report steps, in order. The names are saved with the draft,
/// so a restarted app opens the same step.
enum ReportDraftStep { photos, place, details, review }

class ReportDraft {
  const ReportDraft({
    required this.title,
    required this.description,
    required this.category,
    required this.location,
    required this.community,
    this.latitude,
    this.longitude,
    this.region,
    this.assembly,
    this.photoPaths = const <String>[],
    this.photoIsFromCamera = const <bool>[],
    this.submissionKey,
    this.categoryChosen = false,
  });

  static const empty = ReportDraft(
    title: '',
    description: '',
    category: '',
    location: '',
    community: '',
  );

  final String title;
  final String description;
  final String category;
  final String location;
  final String community;
  final double? latitude;
  final double? longitude;
  final Region? region;
  final String? assembly;
  final List<String> photoPaths;
  final List<bool> photoIsFromCamera;
  final String? submissionKey;

  /// True once the person picked [category] themselves. Until then it follows
  /// their words.
  final bool categoryChosen;

  int get photoCount => photoPaths.length;

  bool get isEmpty =>
      photoPaths.isEmpty &&
      title.trim().isEmpty &&
      description.trim().isEmpty &&
      latitude == null;

  ReportDraft copyWith({
    String? title,
    String? description,
    String? category,
    String? location,
    String? community,
    double? latitude,
    double? longitude,
    Region? region,
    String? assembly,
    List<String>? photoPaths,
    List<bool>? photoIsFromCamera,
    String? submissionKey,
    bool? categoryChosen,
  }) {
    return ReportDraft(
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      location: location ?? this.location,
      community: community ?? this.community,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      region: region ?? this.region,
      assembly: assembly ?? this.assembly,
      photoPaths: photoPaths ?? this.photoPaths,
      photoIsFromCamera: photoIsFromCamera ?? this.photoIsFromCamera,
      submissionKey: submissionKey ?? this.submissionKey,
      categoryChosen: categoryChosen ?? this.categoryChosen,
    );
  }

  factory ReportDraft.fromMap(Map<String, dynamic> map) {
    final regionName = map['region'] as String?;
    final photoPaths =
        (map['photoPaths'] as List<dynamic>?)?.whereType<String>().toList() ??
        const <String>[];
    final encodedSources = (map['photoIsFromCamera'] as List<dynamic>?)
        ?.whereType<bool>()
        .toList();
    return ReportDraft(
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      category: map['category'] as String? ?? '',
      location: map['location'] as String? ?? '',
      community: map['community'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      region: regionName == null
          ? null
          : Region.values.cast<Region?>().firstWhere(
              (region) => region?.name == regionName,
              orElse: () => null,
            ),
      assembly: map['assembly'] as String?,
      submissionKey: map['submissionKey'] as String?,
      categoryChosen: map['categoryChosen'] == true,
      photoPaths: photoPaths,
      photoIsFromCamera: [
        for (var index = 0; index < photoPaths.length; index++)
          encodedSources != null && index < encodedSources.length
              ? encodedSources[index]
              : false,
      ],
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'title': title,
      'description': description,
      'category': category,
      'location': location,
      'community': community,
      'latitude': latitude,
      'longitude': longitude,
      'region': region?.name,
      'assembly': assembly,
      'photoPaths': photoPaths,
      'photoIsFromCamera': photoIsFromCamera,
      'photoCount': photoCount,
      'submissionKey': submissionKey,
      'categoryChosen': categoryChosen,
    };
  }
}
