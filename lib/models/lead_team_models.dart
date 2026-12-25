import 'technician_models.dart';

/// Simplified report submission lifecycle shown in the Lead Technician monitor.
enum LeadReportState {
  notStarted,
  pendingReport,
  submitted,
  needsRevision,
}

/// Aggregated status and progress for a single job / scheduled shift viewed by
/// a Lead Technician or Admin.
class LeadTeamJobProgress {
  const LeadTeamJobProgress({
    required this.jobId,
    required this.jobCode,
    required this.title,
    this.vesselOrProject,
    this.priority,
    required this.status,
    required this.progressPercent,
    this.assignedTechnicians = const [],
    this.activeTechnicians = const [],
    this.activeCheckInAt,
    required this.reportState,
    this.latestReport,
  });

  final String jobId;
  final String jobCode;
  final String title;
  final String? vesselOrProject;
  final String? priority;
  final String status;

  /// Completion percentage clamped to `0..100`.
  final int progressPercent;

  /// Display names of all assigned technicians on this job.
  final List<String> assignedTechnicians;

  /// Display names of technicians currently `ON SITE` on this job.
  final List<String> activeTechnicians;

  /// Earliest active check-in ISO timestamp (if any crew member is on site).
  final String? activeCheckInAt;

  final LeadReportState reportState;

  /// Latest submitted/draft/returned report item for drill-down into
  /// `TechnicianReportDetailScreen`.
  final TechnicianHistoryItem? latestReport;

  bool get isOnSite => activeTechnicians.isNotEmpty;
}

/// Per-technician live snapshot shown in the Crew tab of `LeadTeamMonitorScreen`.
class LeadTeamMemberStatus {
  const LeadTeamMemberStatus({
    required this.name,
    this.isOnSite = false,
    this.activeJobCode,
    this.activeJobTitle,
    this.activeCheckInAt,
    this.completedToday = 0,
    this.pendingReportCount = 0,
    this.submittedReportCount = 0,
  });

  final String name;
  final bool isOnSite;
  final String? activeJobCode;
  final String? activeJobTitle;
  final String? activeCheckInAt;
  final int completedToday;
  final int pendingReportCount;
  final int submittedReportCount;
}

/// Full dashboard snapshot for `LeadTeamMonitorScreen`.
class LeadTeamOverviewData {
  const LeadTeamOverviewData({
    required this.jobs,
    required this.members,
    required this.onSiteCount,
    required this.pendingReportCount,
    required this.submittedCount,
    required this.returnedCount,
    required this.overallProgressPercent,
    required this.fetchedAt,
  });

  final List<LeadTeamJobProgress> jobs;
  final List<LeadTeamMemberStatus> members;
  final int onSiteCount;
  final int pendingReportCount;
  final int submittedCount;
  final int returnedCount;
  final int overallProgressPercent;
  final DateTime fetchedAt;
}
