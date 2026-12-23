import '../../../models/region.dart';
import 'ministry_analytics_data.dart';

/// One row of "Municipality Performance" on Home.
class RegionalLeaderItem {
  const RegionalLeaderItem({
    required this.name,
    required this.region,
    required this.resolvedPercent,
    required this.responseTimeLabel,
  });

  final String name;
  final Region region;
  final int resolvedPercent;
  final String responseTimeLabel;
}

/// The figures over the assemblies, for one region or all of them. Null means
/// nothing was recorded to work it out from.
class MunicipalPerformanceData {
  const MunicipalPerformanceData({
    required this.firstReviewHours,
    required this.resolutionPercent,
    required this.quickRate,
    required this.open,
    required this.days,
    required this.firstReviews,
    required this.confirmedFixes,
  });

  final double? firstReviewHours;
  final int? resolutionPercent;
  final int? quickRate;
  final int open;

  /// The last 7 days, as "17 Dec".
  final List<String> days;
  final List<int> firstReviews;
  final List<int> confirmedFixes;
}

class MinistryOfficerContact {
  const MinistryOfficerContact({
    required this.publicId,
    required this.name,
    required this.phone,
  });

  final String publicId;
  final String name;
  final String phone;
}

/// How one assembly is doing, from its own reports, and who to call there.
class AssemblyArea {
  const AssemblyArea({
    required this.name,
    required this.region,
    required this.total,
    required this.open,
    required this.resolvedPercent,
    required this.quickRate,
    required this.recent,
    required this.firstReviewHours,
    required this.trend,
    this.officers = const [],
  });

  /// Under this the 48 hour rate is shown in red.
  static const int lowRate = 50;

  final String name;
  final Region region;
  final int total;
  final int open;
  final int resolvedPercent;

  /// Percent of the resolved reports approved within 48 hours of being sent.
  /// Null when none has been timed.
  final int? quickRate;

  /// Reports sent in the last 30 days.
  final int recent;
  final double? firstReviewHours;

  /// The last 12 weeks.
  final ReportTrend trend;
  final List<MinistryOfficerContact> officers;

  bool get isLow => quickRate != null && quickRate! < lowRate;
}
