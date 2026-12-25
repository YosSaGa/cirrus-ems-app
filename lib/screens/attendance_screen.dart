import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../l10n/app_strings.dart';
import '../models/captured_photo.dart';
import '../services/app_preferences_service.dart';
import '../services/attendance_service.dart';
import '../services/auth_service.dart';
import '../services/daily_break_quota_store.dart';
import '../services/local_photo_store.dart';
import '../services/location_service.dart';
import '../services/new_job_tracker.dart';
import '../services/notification_history_store.dart';
import '../services/photo_watermark_service.dart';
import '../services/technician_service.dart';
import '../services/work_timer_notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/session_transition.dart';
import '../widgets/detail_row.dart';
import '../widgets/ambient_panel.dart';
import '../widgets/dynamic_island_toast.dart';
import '../widgets/job_completed_dialog.dart';
import '../widgets/live_clock.dart';
import '../widgets/marine_motion_loaders.dart';
import '../widgets/new_job_popup_dialog.dart';
import 'office_report_screen.dart';
import 'technician_returned_reports_screen.dart';
import '../widgets/notification_bell_button.dart';
import '../widgets/primary_action_button.dart';
import '../widgets/primary_cta_button.dart';
import '../widgets/status_banner.dart';
import '../widgets/status_chip.dart';
import '../widgets/technician_attendance_section.dart';
import '../widgets/time_action_button.dart';
import 'attendance_camera_screen.dart';
import 'login_screen.dart';
import 'profile_screen.dart';
import 'technician_history_screen.dart';
import 'technician_report_screen.dart';
import 'technician_schedule_screen.dart';

/// Controls whether [AttendanceScreen] renders the legacy combined view,
/// the pure 4-window attendance scanner, or the dedicated Technician workbench.
enum AttendanceScreenMode {
  combined,
  attendanceOnly,
  technicianWorkbench,
}

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({
    super.key,
    this.mode = AttendanceScreenMode.combined,
    this.isTabActiveListenable,
    this.pendingSelectJobNotifier,
    this.refreshSignalListenable,
    this.onOpenDrawer,
    this.onOpenProfile,
    this.onOpenAttendanceTab,
    this.onAttendanceChanged,
    this.onAttendanceDueChanged,
    this.onTechnicianDueChanged,
    this.onTechnicianWorkingChanged,
  });

  final AttendanceScreenMode mode;
  final ValueListenable<bool>? isTabActiveListenable;
  final ValueNotifier<TechnicianJob?>? pendingSelectJobNotifier;
  final ValueListenable<int>? refreshSignalListenable;
  final VoidCallback? onOpenDrawer;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenAttendanceTab;
  final VoidCallback? onAttendanceChanged;
  final ValueChanged<bool>? onAttendanceDueChanged;
  final ValueChanged<bool>? onTechnicianDueChanged;
  final ValueChanged<bool>? onTechnicianWorkingChanged;

  /// Returns `true` when the technician has selectable work to start, a
  /// pending report after checkout, or a returned report awaiting revision.
  static bool isTechnicianActionDue(
    TechnicianDashboardData? data, {
    int returnedReportCount = 0,
  }) {
    if (returnedReportCount > 0) return true;
    if (data == null) return false;
    if (data.hasPendingReport) return true;
    final activeIds = data.activeJobIds;
    final workedTodayIds = data.todaySessions
        .where((s) => !s.isActive)
        .map((s) => s.jobId)
        .toSet();
    final breakJobId = data.breakSession?.jobId;
    return data.jobs.any(
      (j) =>
          j.isSelectableForCheckIn &&
          !activeIds.contains(j.id) &&
          !workedTodayIds.contains(j.id) &&
          j.id != breakJobId,
    );
  }

  /// Returns `true` when one of the 4 attendance windows (`morning_in`,
  /// `lunch_out`, `afternoon_in`, `leave`) is currently open and has not been
  /// completed for the current work date.
  static bool isWindowDue(
    Map<String, dynamic>? status,
    Set<String> completedWindowCodes,
  ) {
    final code = status?['currentWindowCode']?.toString().trim();
    if (code == null || code.isEmpty || !_windowDisplayInfo.containsKey(code)) {
      return false;
    }
    if (completedWindowCodes.contains(code)) return false;
    final currentWorkDate = status?['currentWorkDate']?.toString();
    final latest = status?['latestCountedEvent'];
    if (latest is Map &&
        latest['workDate']?.toString() == currentWorkDate &&
        latest['windowCode']?.toString() == code) {
      return false;
    }
    return true;
  }

  @visibleForTesting
  static DateTime Function() debugNowProvider = DateTime.now;

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _WindowInfo {
  final String label;
  final String kind;
  final IconData icon;
  const _WindowInfo(this.label, this.kind, this.icon);
}

const Map<String, _WindowInfo> _windowDisplayInfo = {
  'morning_in': _WindowInfo('Morning In', 'in', Icons.wb_sunny_outlined),
  'lunch_out': _WindowInfo('Lunch Out', 'lunch', Icons.restaurant),
  'afternoon_in': _WindowInfo('Afternoon In', 'in', Icons.wb_twilight),
  'leave': _WindowInfo('Leave', 'out', Icons.logout),
};

const List<String> _windowStepOrder = [
  'morning_in',
  'lunch_out',
  'afternoon_in',
  'leave',
];

enum _AccountMenuAction { profile, signOut }

class _AttendanceScreenState extends State<AttendanceScreen>
    with WidgetsBindingObserver {
  bool _loading = true;
  double _refreshIconTurns = 0.0;

  Map<String, dynamic>? _status;
  String? _statusError;

  // claude_prompt.txt (v172 -- Attendance Progress Status-Based Segment
  // Colors): the existing Attendance Status API's `latestEvent` is a
  // single, most-recent-overall scan (not even guaranteed to be today's,
  // per `_mobileTodaysActivity`'s own `isLatestEventToday` guard above) --
  // it cannot tell "Morning In and Afternoon In both recorded today, Lunch
  // Out skipped" apart from "only Afternoon In recorded", which Required
  // Behavior #5 explicitly requires distinguishing. The one existing,
  // already-integrated source that actually lists every counted scan for
  // a given work date is `AttendanceService.getMyScans()` (the v140 My
  // Scans API, already used by `history_screen.dart` the same way) --
  // reused here read-only, with no backend change, to build the set of
  // window codes actually completed today.
  Set<String> _completedWindowCodes = {};

  PendingAttendanceRequestLookup? _pendingLookup;
  String? _pendingError;

  bool _actionInProgress = false;
  String? _actionError;

  bool _navigatingToLogin = false;

  String? _userName;
  bool _isTechnician = false;
  TechnicianDashboardData? _techData;
  List<Map<String, dynamic>> _returnedReports = const [];
  TechnicianJob? _selectedTechJob;
  Timer? _techPollTimer;
  bool _techPollingInFlight = false;
  Timer? _attendancePollTimer;
  bool _attendancePollingInFlight = false;
  bool _reportScreenOpen = false;
  bool _newJobPopupOpen = false;
  bool _firstTechnicianDashboardLoad = true;
  String? _promptedPendingReportSessionId;
  String? _dismissedMidDayWindowKey;
  final Set<String> _notifiedUnassignedSessionIds = {};
  final Set<String> _notifiedCancelledSessionIds = {};
  final Set<String> _handledAutoClosedSessionIds = {};
  final Set<String> _notifiedOverdueClosedIds = {};
  DailyBreakQuotaState? _dailyBreakQuota;
  Timer? _breakAutoResumeTimer;
  bool _autoResumingBreak = false;
  List<AttendanceWindowConfig> _attendanceWindows = const [];

  bool get _isWidgetTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  bool get _isTechnicianMode =>
      _isTechnician && widget.mode != AttendanceScreenMode.attendanceOnly;

  bool get _isTechnicianWorkbench =>
      widget.mode == AttendanceScreenMode.technicianWorkbench;

  bool get _usesOfficeAttendanceFlow {
    if (!_isTechnicianMode) return true;
    final data = _techData;
    if (data == null) return false;
    return data.activeSession == null &&
        data.breakSession == null &&
        data.pendingReportSession == null &&
        data.jobs.isEmpty;
  }

  // claude_prompt.txt (v171 §3 "Web may retain its existing in-memory
  // behavior ... do not implement IndexedDB"): on every OTHER platform,
  // a captured photo is persisted durably via `LocalPhotoStore` (an
  // app-private file, path recorded in the pending request -- survives
  // an app restart). Web has no comparable durable, app-private file
  // store (`path_provider` has no web implementation), so this one field
  // is the sole remaining in-memory fallback, used ONLY when `kIsWeb` --
  // a direct descendant of v161's original `_pendingUploadPhoto`, now
  // narrowed to exactly the one platform that still needs it.
  CapturedPhoto? _webInMemoryPhoto;

  // claude_prompt.txt (v161 §7 "show upload progress / submission
  // progress separately where practical"): a short label shown next to
  // the Check-In action while `_actionInProgress` is true, naming which
  // of the three distinct steps (camera / upload / submit) is currently
  // running. `_actionInProgress` itself continues to gate duplicate taps
  // exactly as it always has.
  String? _checkInStageLabel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.isTabActiveListenable?.addListener(_onTabActiveChanged);
    widget.pendingSelectJobNotifier?.addListener(_onPendingSelectJob);
    widget.refreshSignalListenable?.addListener(_onExternalRefreshSignal);
    TechnicianService.returnedReportCount.addListener(
      _onReturnedReportCountChanged,
    );
    _loadInitial();
    _loadUserName();
  }

  @override
  void dispose() {
    DynamicIslandToast.dismiss();
    widget.isTabActiveListenable?.removeListener(_onTabActiveChanged);
    widget.pendingSelectJobNotifier?.removeListener(_onPendingSelectJob);
    widget.refreshSignalListenable?.removeListener(_onExternalRefreshSignal);
    TechnicianService.returnedReportCount.removeListener(
      _onReturnedReportCountChanged,
    );
    _techPollTimer?.cancel();
    _attendancePollTimer?.cancel();
    _breakAutoResumeTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onReturnedReportCountChanged() {
    if (!mounted || !_isTechnicianMode || TechnicianService.isUsingMockOverride) {
      return;
    }
    unawaited(_refreshReturnedReports());
  }

  Future<void> _refreshReturnedReports() async {
    try {
      final reports = await TechnicianService.getReturnedReports();
      final markers = reports
          .map((r) => '${r['id']}:${r['updatedAt'] ?? r['updated_at'] ?? ''}')
          .where((m) => m != ':')
          .toList(growable: false);
      unawaited(WorkTimerNotificationService.syncReturnedReportMarkers(markers));
      if (!mounted) return;
      final changed =
          _returnedReportsSignature(reports) !=
          _returnedReportsSignature(_returnedReports);
      if (changed) {
        setState(() => _returnedReports = reports);
        _notifyTechnicianDue();
      }
      final user = await AuthService.getSavedUser();
      final uid = user?['id']?.toString().trim() ?? '';
      if (uid.isNotEmpty) {
        unawaited(
          NotificationHistoryStore.syncFromTechnicianData(
            userId: uid,
            jobs: const [],
            returnedReports: reports,
            reconcileRevisions: true,
          ),
        );
      }
    } catch (_) {}
  }

  static String _returnedReportsSignature(List<Map<String, dynamic>> reports) =>
      reports
          .map((r) => '${r['id']}:${r['updatedAt'] ?? r['updated_at'] ?? ''}')
          .join('|');

  Future<void> _openReturnedReport(Map<String, dynamic> report) async {
    final id = report['id']?.toString();
    if (id == null || id.isEmpty) return;
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TechnicianHistoryScreen(revisionReportId: id),
      ),
    );
    if (!mounted) return;
    if (submitted == true) {
      setState(() {
        _returnedReports = _returnedReports
            .where((entry) => entry['id']?.toString() != id)
            .toList(growable: false);
      });
      _notifyTechnicianDue();
      unawaited(_loadInitial(userTriggered: false));
    } else {
      unawaited(_refreshReturnedReports());
    }
  }

  Future<void> _openAllReturnedReports() async {
    final anySubmitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TechnicianReturnedReportsScreen(
          initialReports: _returnedReports,
        ),
      ),
    );
    if (!mounted) return;
    if (anySubmitted == true) {
      unawaited(_loadInitial(userTriggered: false));
    } else {
      unawaited(_refreshReturnedReports());
    }
  }

  void _onExternalRefreshSignal() {
    if (!mounted || _navigatingToLogin || _actionInProgress) return;
    if (_isTechnicianMode) {
      unawaited(_loadInitial());
    } else if (!_isWidgetTest) {
      unawaited(_pollAttendanceStatusSilently());
    }
  }

  void _onPendingSelectJob() {
    final job = widget.pendingSelectJobNotifier?.value;
    if (job == null || !mounted) return;
    widget.pendingSelectJobNotifier!.value = null;
    setState(() {
      _selectedTechJob = job;
      _actionError = null;
    });
    if (_isTechnicianMode &&
        !(_techData?.jobs.any((j) => j.id == job.id) ?? false)) {
      unawaited(_pollTechnicianJobsSilently());
    }
  }

  Future<void> _handleNewJobsDetected(
    String userId,
    List<TechnicianJob> newJobs,
  ) async {
    if (newJobs.isEmpty ||
        !mounted ||
        !AppPreferencesService.jobAlertsEnabled) {
      return;
    }

    unawaited(
      NotificationHistoryStore.syncFromTechnicianData(
        userId: userId,
        jobs: newJobs,
      ),
    );

    final primary = newJobs.firstWhere(
      (j) => j.isMine,
      orElse: () => newJobs.first,
    );
    final alertTitle = newJobs.length == 1
        ? AppStrings.t(
            'New Job: ${primary.jobCode}',
            'มีงานใหม่เข้า: ${primary.jobCode}',
            'Kerja Baharu: ${primary.jobCode}',
          )
        : AppStrings.t(
            '${newJobs.length} New Jobs Assigned',
            'มีงานใหม่เข้า ${newJobs.length} งาน',
            '${newJobs.length} Kerja Baharu',
          );
    final alertParts = <String>[
      if (primary.title.isNotEmpty) primary.title,
      if (primary.vesselName != null && primary.vesselName!.isNotEmpty)
        primary.vesselName!,
      if (!_hasScannedAttendanceToday)
        AppStrings.t(
          'Please scan attendance first',
          'อย่าลืมไปสแกนเข้างานด้วย',
          'Sila imbas kehadiran dahulu',
        ),
    ];
    final alertBody = alertParts.isEmpty
        ? primary.jobCode
        : alertParts.join(' · ');

    unawaited(
      WorkTimerNotificationService.showNewJobAlert(
        title: alertTitle,
        body: alertBody,
        vibrate: AppPreferencesService.hapticsEnabled,
      ),
    );

    if (_reportScreenOpen ||
        _newJobPopupOpen ||
        ModalRoute.of(context)?.isCurrent != true) {
      DynamicIslandToast.show(
        context,
        badge: newJobs.length == 1
            ? AppStrings.t('NEW JOB', 'งานใหม่', 'KERJA BARU')
            : AppStrings.t(
                '${newJobs.length} NEW JOBS',
                'งานใหม่ ${newJobs.length} งาน',
                '${newJobs.length} KERJA BARU',
              ),
        title: primary.jobCode,
        subtitle: alertBody,
        actionLabel: AppStrings.t('View', 'ดูงาน', 'Lihat'),
        onAction: () {
          if (!mounted) return;
          if (primary.isSelectableForCheckIn) {
            setState(() {
              _selectedTechJob = primary;
              _actionError = null;
            });
          } else {
            unawaited(_openTechnicianSchedule());
          }
        },
      );
      return;
    }

    _newJobPopupOpen = true;
    NewJobPopupResult result;
    try {
      result = await showNewJobPopupDialogWithAction(
        context,
        jobs: newJobs,
        hasScannedAttendanceToday: _hasScannedAttendanceToday,
      );
      if (result.action == NewJobPopupAction.viewJob ||
          result.action == NewJobPopupAction.acknowledge) {
        await NewJobTracker.markReviewDismissed(
          userId,
          newJobs.map((j) => j.id),
        );
      }
    } finally {
      _newJobPopupOpen = false;
    }

    final chosen = result.job;
    if (result.action == NewJobPopupAction.viewJob &&
        chosen != null &&
        mounted) {
      if (chosen.isSelectableForCheckIn) {
        setState(() {
          _selectedTechJob = chosen;
          _actionError = null;
        });
      } else {
        unawaited(_openTechnicianSchedule());
      }
    }
  }

  bool get _isTabActive => widget.isTabActiveListenable?.value ?? true;

  void _onTabActiveChanged() {
    if (!mounted) return;
    if (!_isTabActive) {
      _attendancePollTimer?.cancel();
      _attendancePollTimer = null;
      _techPollTimer?.cancel();
      _techPollTimer = null;
      return;
    }
    if (!_isWidgetTest) {
      _ensureAttendancePolling();
      _pollAttendanceStatusSilently();
    }
    if (_isTechnicianMode && !TechnicianService.isUsingMockOverride) {
      _ensureTechnicianPolling();
      _pollTechnicianJobsSilently();
    }
    if (_isTechnicianMode && _techData?.breakSession != null) {
      unawaited(_syncDailyBreakQuota(_techData));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_isTabActive) {
        if (!_isWidgetTest) {
          _ensureAttendancePolling();
          _pollAttendanceStatusSilently();
        }
        if (_isTechnicianMode && !TechnicianService.isUsingMockOverride) {
          _ensureTechnicianPolling();
          _pollTechnicianJobsSilently();
        }
        if (_isTechnicianMode && _techData?.breakSession != null) {
          unawaited(_syncDailyBreakQuota(_techData));
        }
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _attendancePollTimer?.cancel();
      _attendancePollTimer = null;
      _techPollTimer?.cancel();
      _techPollTimer = null;
    }
  }

  void _ensureAttendancePolling() {
    if (_isWidgetTest || !_isTabActive) return;
    _attendancePollTimer ??= Timer.periodic(
      const Duration(seconds: 30),
      (_) => _pollAttendanceStatusSilently(),
    );
  }

  Future<void> _pollAttendanceStatusSilently() async {
    if (!mounted ||
        !_isTabActive ||
        _isWidgetTest ||
        _attendancePollingInFlight ||
        _actionInProgress ||
        _loading ||
        _reportScreenOpen ||
        _navigatingToLogin) {
      return;
    }
    _attendancePollingInFlight = true;
    try {
      final status = await AttendanceService.getAttendanceStatus();
      if (!mounted || _navigatingToLogin) return;
      final completedWindowCodes = await _fetchCompletedWindowCodes(
        status['currentWorkDate']?.toString(),
      );
      if (_techData != null) {
        completedWindowCodes.addAll(_techData!.completedWindows);
      }
      if (!mounted || _navigatingToLogin) return;
      final statusChanged = jsonEncode(status) != jsonEncode(_status);
      final windowsChanged = !setEquals(
        completedWindowCodes,
        _completedWindowCodes,
      );
      if (!statusChanged && !windowsChanged && _statusError == null) {
        return;
      }
      setState(() {
        _status = status;
        _statusError = null;
        _completedWindowCodes = completedWindowCodes;
      });
      _notifyAttendanceDue();
    } on AttendanceApiException catch (e) {
      _redirectIfAuthFailure(e);
    } catch (_) {
      // Silent background poll — ignore transient network blips
    } finally {
      _attendancePollingInFlight = false;
    }
  }

  void _ensureTechnicianPolling() {
    if (!_isTechnicianMode ||
        TechnicianService.isUsingMockOverride ||
        !_isTabActive) {
      return;
    }
    _techPollTimer ??= Timer.periodic(
      const Duration(seconds: 10),
      (_) => _pollTechnicianJobsSilently(),
    );
  }

  static String _techDashboardSignature(TechnicianDashboardData? data) {
    if (data == null) return 'null';
    final jobsSig = data.jobs
        .map(
          (j) =>
              '${j.id}:${j.jobCode}:${j.status}:${j.reportSubmitted}:${j.lastCheckoutStatus}',
        )
        .join('|');
    final activeIds = data.allActiveSessions.map((s) => s.id).join(',');
    final pendingIds = data.allPendingReportSessions.map((s) => s.id).join(',');
    return '${data.workDate}|$activeIds|${data.breakSession?.id}|'
        '$pendingIds|${data.todaySessions.length}|'
        '${data.completedWindows.join(',')}|$jobsSig';
  }

  Future<void> _pollTechnicianJobsSilently() async {
    if (!mounted ||
        !_isTabActive ||
        !_isTechnicianMode ||
        _techPollingInFlight ||
        _reportScreenOpen ||
        _actionInProgress ||
        _loading) {
      return;
    }
    _techPollingInFlight = true;
    try {
      final fresh = await TechnicianService.getMyJobs(
        prefetchedAttendanceStatus: _status,
      );
      final returnedReports = await TechnicianService.getReturnedReports()
          .catchError((_) => _returnedReports);
      if (!mounted) return;

      final selectionCleared =
          _selectedTechJob != null &&
          !fresh.jobs.any(
            (j) => j.id == _selectedTechJob!.id && j.isSelectableForCheckIn,
          );
      final nextCompleted = {
        ..._completedWindowCodes,
        ...fresh.completedWindows,
      };
      final windowsChanged = !setEquals(nextCompleted, _completedWindowCodes);
      final dataChanged =
          _techDashboardSignature(fresh) !=
          _techDashboardSignature(_techData);
      final returnedChanged =
          _returnedReportsSignature(returnedReports) !=
          _returnedReportsSignature(_returnedReports);

      if (dataChanged || selectionCleared || windowsChanged || returnedChanged) {
        setState(() {
          _techData = fresh;
          _returnedReports = returnedReports;
          if (selectionCleared) {
            _selectedTechJob = null;
          }
          if (windowsChanged) {
            _completedWindowCodes = nextCompleted;
          }
        });
        _notifyTechnicianDue();
      }

      unawaited(
        WorkTimerNotificationService.syncForActiveSession(fresh.activeSession),
      );
      unawaited(
        WorkTimerNotificationService.syncForPendingReport(
          fresh.pendingReportSession,
        ),
      );
      if (dataChanged || fresh.breakSession != null) {
        unawaited(_syncDailyBreakQuota(fresh));
      }
      _notifyUnassignedSession(fresh);
      _notifyCancelledSession(fresh);
      unawaited(_notifyOverdueAutoClosedSessions(fresh));
      _handleAutoClosedOvernightSessions(fresh);

      if (fresh.pendingReportSession != null && fresh.activeSession == null) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _maybePromptPendingReport(fresh),
        );
      }

      final uid =
          (await AuthService.getSavedUser())?['id']?.toString().trim() ?? '';
      if (uid.isNotEmpty) {
        unawaited(
          WorkTimerNotificationService.syncNewJobBackgroundMonitor(
            enabled: AppPreferencesService.jobAlertsEnabled,
            knownJobIds: NewJobTracker.selectableJobIds(fresh.jobs).toList(),
          ),
        );
        final detected = await NewJobTracker.detectAndRecord(
          userId: uid,
          jobs: fresh.jobs,
        );
        final newJobs = detected
            .where((j) => !fresh.activeJobIds.contains(j.id))
            .toList(growable: false);
        if (newJobs.isNotEmpty && mounted) {
          await _handleNewJobsDetected(uid, newJobs);
        }
      }
    } catch (_) {
      // Silent background poll — ignore transient network blips
    } finally {
      _techPollingInFlight = false;
    }
  }

  Future<void> _loadUserName() async {
    final user = await AuthService.getSavedUser();
    if (!mounted) return;
    final name = AuthService.preferredDisplayName(user);
    if (name.isNotEmpty) {
      setState(() => _userName = name);
    }
  }

  Future<void> _loadInitial({bool userTriggered = false}) async {
    final sw = userTriggered ? (Stopwatch()..start()) : null;
    setState(() {
      _loading = true;
      _actionError = null;
      if (userTriggered) {
        _refreshIconTurns += 1.0;
      }
    });

    Map<String, dynamic>? status;
    PendingAttendanceRequestLookup? pending;
    String? statusError;
    String? pendingError;
    TechnicianDashboardData? techData;
    List<Map<String, dynamic>> returnedReports = const [];
    String? techError;
    List<AttendanceWindowConfig> attendanceWindows = _attendanceWindows;

    final isTechnician = await AuthService.isTechnician();

    Future<void> loadWindows() async {
      final fetched = await AttendanceService.fetchAttendanceWindows();
      if (fetched.isNotEmpty) {
        attendanceWindows = fetched;
      }
    }

    Future<void> loadStatus() async {
      try {
        status = await AttendanceService.getAttendanceStatus();
      } on AttendanceApiException catch (e) {
        if (_redirectIfAuthFailure(e)) return;
        statusError = _messageForApiException(e);
      } catch (e) {
        statusError = _genericErrorMessage(e);
      }
    }

    Future<void> loadPending() async {
      try {
        pending = await AttendanceService.getPendingRequestForCurrentUser();
      } catch (e) {
        pendingError = _genericErrorMessage(e);
      }
    }

    Future<void> loadTechnician() async {
      if (!isTechnician || widget.mode == AttendanceScreenMode.attendanceOnly) {
        return;
      }
      try {
        techData = await TechnicianService.getMyJobs(
          forceRefreshReference: _techData != null,
        );
      } catch (e) {
        techError = _genericErrorMessage(e);
      }
    }

    Future<void> loadReturnedReports() async {
      if (!isTechnician || widget.mode == AttendanceScreenMode.attendanceOnly) {
        return;
      }
      try {
        returnedReports = await TechnicianService.getReturnedReports();
      } catch (_) {}
    }

    await Future.wait([
      loadStatus(),
      loadPending(),
      loadTechnician(),
      loadReturnedReports(),
      loadWindows(),
    ]);

    final completedWindowCodes = await _fetchCompletedWindowCodes(
      status?['currentWorkDate']?.toString(),
    );
    if (techData != null) {
      completedWindowCodes.addAll(techData!.completedWindows);
    }

    if (sw != null && !_isWidgetTest && mounted) {
      final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (!reduceMotion) {
        final remaining = 550 - sw.elapsedMilliseconds;
        if (remaining > 0) {
          await Future<void>.delayed(Duration(milliseconds: remaining));
        }
      }
    }
    if (!mounted || _navigatingToLogin) return;

    TechnicianJob? nextSelected = _selectedTechJob;
    if (techData != null) {
      if (nextSelected != null &&
          (techData!.activeJobIds.contains(nextSelected.id) ||
              !techData!.jobs.any(
                (j) => j.id == nextSelected!.id && j.isSelectableForCheckIn,
              ))) {
        nextSelected = null;
      }
    }

    setState(() {
      _isTechnician = isTechnician;
      _techData = techData;
      _returnedReports = returnedReports;
      _selectedTechJob = nextSelected;
      _status = status;
      _statusError = statusError;
      _pendingLookup = pending;
      _pendingError = pendingError;
      if (techError != null && _actionError == null) {
        _actionError = techError;
      }
      _completedWindowCodes = completedWindowCodes;
      _attendanceWindows = attendanceWindows;
      _loading = false;
    });
    _notifyAttendanceDue();
    _notifyTechnicianDue();
    _ensureAttendancePolling();
    _ensureTechnicianPolling();
    final ownsTechnicianLifecycle =
        widget.mode != AttendanceScreenMode.attendanceOnly;
    if (ownsTechnicianLifecycle) {
      unawaited(_syncDailyBreakQuota(techData));
      unawaited(
        WorkTimerNotificationService.syncForActiveSession(
          _isTechnicianMode ? techData?.activeSession : null,
        ),
      );
      if (!_isTechnicianMode || techData != null) {
        unawaited(
          WorkTimerNotificationService.syncForPendingReport(
            _isTechnicianMode ? techData?.pendingReportSession : null,
          ),
        );
      }
      WidgetsBinding.instance.addPostFrameCallback(
        (_) {
          _notifyUnassignedSession(techData);
          _notifyCancelledSession(techData);
          unawaited(_notifyOverdueAutoClosedSessions(techData));
          _handleAutoClosedOvernightSessions(techData);
          _maybePromptPendingReport(techData);
        },
      );
      if (_isTechnicianMode && techData != null) {
        final firstDashboardLoad = _firstTechnicianDashboardLoad;
        _firstTechnicianDashboardLoad = false;
        final uid =
            (await AuthService.getSavedUser())?['id']?.toString().trim() ?? '';
        if (uid.isNotEmpty && mounted) {
          unawaited(
            WorkTimerNotificationService.syncNewJobBackgroundMonitor(
              enabled: AppPreferencesService.jobAlertsEnabled,
              knownJobIds: NewJobTracker.selectableJobIds(
                techData!.jobs,
              ).toList(),
            ),
          );
          final detected = (await NewJobTracker.detectAndRecord(
            userId: uid,
            jobs: techData!.jobs,
          )).where((j) => !techData!.activeJobIds.contains(j.id)).toList(growable: false);
          if (detected.isNotEmpty && mounted &&
              !(firstDashboardLoad && widget.isTabActiveListenable != null)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                unawaited(_handleNewJobsDetected(uid, detected));
              }
            });
          }
        }
      } else if (!isTechnician) {
        unawaited(WorkTimerNotificationService.cancelNewJobBackgroundMonitor());
      }
    }
  }

  Future<void> _notifyOverdueAutoClosedSessions(
    TechnicianDashboardData? data,
  ) async {
    final overdue =
        data?.overdueAutoSubmittedSessions ?? const <TechnicianWorkSession>[];
    if (!mounted || overdue.isEmpty) return;
    final fresh = overdue
        .where((s) => _notifiedOverdueClosedIds.add(s.id))
        .toList(growable: false);
    if (fresh.isEmpty) return;
    if (!(data?.hasActiveSession ?? false)) {
      unawaited(WorkTimerNotificationService.cancel());
    }
    final codes = fresh.map((s) => s.jobCode).join(', ');
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        key: const Key('overdue-report-auto-closed-dialog'),
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.surface),
        ),
        title: Row(
          children: [
            Icon(Icons.event_busy_rounded, color: AppColors.error, size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                AppStrings.t(
                  'Job Auto-Closed · Report Overdue',
                  'โดนตัดจบงาน / ส่งรายงานไม่ได้',
                  'Kerja Tamat Auto · Laporan Lewat',
                ),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.neutral,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          AppStrings.t(
            'Job: $codes\n\nReason: Past the 07:00 AM next-day report deadline. The system automatically closed the job and report; late submission is no longer available.',
            'ใบงาน: $codes\n\nเหตุผล: เกินกำหนดส่งรายงาน 07:00 น. ของวันถัดไป — ระบบตัดจบและบันทึกปิดรายงานอัตโนมัติแล้ว ไม่สามารถส่งรายงานย้อนหลังได้',
            'Kerja: $codes\n\nSebab: Melepasi had masa laporan jam 07:00 pagi keesokan harinya. Sistem telah menutup kerja dan laporan secara automatik.',
          ),
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: AppColors.neutral,
          ),
        ),
        actions: [
          FilledButton(
            key: const Key('overdue-report-auto-closed-ok'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.neutral,
              foregroundColor: AppColors.onNeutral,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(AppStrings.t('Understood', 'รับทราบ', 'Faham')),
          ),
        ],
      ),
    );
  }

  void _handleAutoClosedOvernightSessions(TechnicianDashboardData? data) {
    final autoClosed = data?.autoClosedSessions ?? const <TechnicianWorkSession>[];
    if (!mounted || autoClosed.isEmpty) return;
    final fresh = autoClosed
        .where((s) => _handledAutoClosedSessionIds.add(s.id))
        .toList(growable: false);
    if (fresh.isEmpty) return;
    final first = fresh.first;
    if (!(data?.hasActiveSession ?? false)) {
      unawaited(WorkTimerNotificationService.cancel());
    }
    DynamicIslandToast.show(
      context,
      tone: DynamicIslandTone.warning,
      icon: Icons.nightlight_round,
      badge: AppStrings.t(
        'AUTO CHECK-OUT 05:00',
        'ตัดจบงานอัตโนมัติ 05:00 น.',
        'TAMAT AUTO 05:00',
      ),
      title: first.jobCode,
      subtitle: AppStrings.t(
        'Shift auto-closed at 05:00 (In Progress). Please submit your report.',
        'ตัดจบงานอัตโนมัติเมื่อ 05:00 น. (In Progress) — กรุณาเขียนส่งรายงาน',
        'Kerja ditamatkan automatik jam 05:00. Sila hantar laporan.',
      ),
    );
    _promptedPendingReportSessionId = first.id;
    unawaited(_openTechnicianReport(first));
  }

  void _notifyCancelledSession(TechnicianDashboardData? data) {
    final session = data?.cancelledSession;
    if (!mounted ||
        session == null ||
        !_notifiedCancelledSessionIds.add(session.id)) {
      return;
    }
    unawaited(WorkTimerNotificationService.cancel());
    DynamicIslandToast.show(
      context,
      tone: DynamicIslandTone.warning,
      icon: Icons.cancel_outlined,
      badge: AppStrings.t('JOB CANCELLED', 'งานถูกยกเลิก', 'KERJA DIBATALKAN'),
      title: session.jobCode,
      subtitle: AppStrings.t(
        'This job was cancelled or removed. Work timer stopped.',
        'งานนี้ถูกยกเลิกหรือลบออกจากระบบแล้ว — หยุดจับเวลาเรียบร้อย',
        'Kerja ini dibatalkan atau dipadam. Pemasa dihentikan.',
      ),
    );
  }

  void _notifyUnassignedSession(TechnicianDashboardData? data) {
    final session = data?.unassignedSession;
    if (!mounted || session == null ||
        !_notifiedUnassignedSessionIds.add(session.id)) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppStrings.t(
        'This job is no longer assigned to you.',
        'งานนี้ถูกนำออกจากรายการที่มอบหมายให้คุณแล้ว',
        'Kerja ini tidak lagi ditugaskan kepada anda.',
      ))),
    );
  }

  Future<void> _maybePromptPendingReport(TechnicianDashboardData? data) async {
    if (!mounted || _navigatingToLogin) return;
    final pending = data?.pendingReportSession;
    if (pending == null || data?.activeSession != null) return;
    if (_promptedPendingReportSessionId == pending.id) return;
    _promptedPendingReportSessionId = pending.id;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogCtx) => AlertDialog(
          key: const Key('pending-report-startup-dialog'),
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.surface),
          ),
          icon: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.warning.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.assignment_late_outlined,
              color: AppColors.warning,
              size: 26,
            ),
          ),
          title: Text(
            AppStrings.t(
              'Pending Work Report',
              'มีรายงานการทำงานค้างอยู่',
              'Laporan Kerja Tertunda',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.neutral,
            ),
          ),
          content: Text(
            () {
              final lateMin = pending.reportLateMinutes();
              final base = AppStrings.t(
                'You finished ${pending.jobCode} but have not submitted the work report yet. Please complete this report before starting your next job.',
                'คุณจบงาน ${pending.jobCode} แล้ว แต่ยังไม่ได้ส่งรายงานการทำงาน กรุณาส่งรายงานให้เสร็จก่อนเริ่มงานถัดไป',
                'Anda telah menamatkan ${pending.jobCode} tetapi belum menghantar laporan. Sila lengkapkan laporan ini sebelum memulakan kerja seterusnya.',
              );
              if (lateMin <= 0) return base;
              final lateNote = AppStrings.t(
                '\n\nOverdue by $lateMin min (past 07:00 deadline).',
                '\n\nส่งรายงานเกินกำหนด 07:00 น. แล้ว $lateMin นาที',
                '\n\nLewat $lateMin minit (melepasi had 07:00).',
              );
              return '$base$lateNote';
            }(),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          actions: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('pending-report-startup-later-button'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.neutral,
                      side: BorderSide(color: AppColors.cardBorder),
                      minimumSize: const Size(0, 46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                    ),
                    onPressed: () => Navigator.of(dialogCtx).pop(false),
                    child: Text(
                      AppStrings.t('Later', 'ไว้ทีหลัง', 'Nanti'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    key: const Key('pending-report-startup-ok-button'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.neutral,
                      foregroundColor: AppColors.onNeutral,
                      minimumSize: const Size(0, 46),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                    ),
                    onPressed: () => Navigator.of(dialogCtx).pop(true),
                    child: Text(
                      AppStrings.t('Write Now', 'เขียนตอนนี้', 'Tulis Sekarang'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
    );
    if (confirmed == true && mounted) {
      await _openTechnicianReport(pending);
    }
  }

  // claude_prompt.txt (v172 §Required Behavior #6/#7): "the UI must
  // reflect the actual attendance status returned by the existing
  // Attendance Status API" and "refreshing the screen ... must display
  // the same status as the backend" -- scoped to the SAME `workDate` the
  // Status API itself reports as current, so this never shows a stale or
  // mismatched day's completions. Never throws: any failure (including
  // auth) just yields an empty set, which safely renders every segment
  // grey rather than breaking the rest of the screen.
  Future<Set<String>> _fetchCompletedWindowCodes(String? workDate) async {
    if (workDate == null || workDate.isEmpty) return {};
    try {
      final date = DateTime.parse(workDate);
      final scans = await AttendanceService.getMyScans(from: date, to: date);
      return {
        for (final scan in scans)
          if (scan['windowCode'] != null) scan['windowCode'].toString(),
      };
    } catch (_) {
      return {};
    }
  }

  bool? _lastReportedAttendanceDue;
  bool? _lastReportedTechnicianDue;
  bool? _lastReportedTechnicianWorking;

  void _notifyAttendanceDue() {
    final cb = widget.onAttendanceDueChanged;
    if (cb == null) return;
    final due = AttendanceScreen.isWindowDue(_status, _completedWindowCodes);
    if (_lastReportedAttendanceDue == due) return;
    _lastReportedAttendanceDue = due;
    cb(due);
  }

  void _notifyTechnicianDue() {
    final cb = widget.onTechnicianDueChanged;
    if (cb != null) {
      final due = AttendanceScreen.isTechnicianActionDue(_techData);
      if (_lastReportedTechnicianDue != due) {
        _lastReportedTechnicianDue = due;
        cb(due);
      }
    }
    final workingCb = widget.onTechnicianWorkingChanged;
    if (workingCb != null) {
      final working = _techData?.hasActiveSession ?? false;
      if (_lastReportedTechnicianWorking != working) {
        _lastReportedTechnicianWorking = working;
        workingCb(working);
      }
    }
  }

  Future<void> _loadPendingOnly() async {
    try {
      final pending = await AttendanceService.getPendingRequestForCurrentUser();
      if (!mounted) return;
      setState(() {
        _pendingLookup = pending;
        _pendingError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pendingError = _genericErrorMessage(e);
      });
    }
  }

  Future<void> _refreshAfter(Map<String, dynamic> event) async {
    if (mounted) {
      setState(() {
        final patched = Map<String, dynamic>.from(
          _status ?? <String, dynamic>{},
        );
        patched['latestEvent'] = event;
        patched['latestEventCounted'] = event['counted'];
        patched['latestEventNotCountedReason'] = event['notCountedReason'];
        patched['latestEventFlag'] = event['flag'];
        _status = patched;
        _statusError = null;
        // claude_prompt.txt (v172 §Required Behavior #8 "Update the
        // indicator after a successful attendance submission using the
        // existing status-refresh mechanism"): optimistic patch, same as
        // `latestEvent` immediately above -- the authoritative re-fetch
        // below replaces this the moment it returns.
        final windowCode = event['windowCode']?.toString();
        if (windowCode != null && event['counted'] == true) {
          _completedWindowCodes = {..._completedWindowCodes, windowCode};
        }
      });
    }

    try {
      final status = await AttendanceService.getAttendanceStatus();
      final completedWindowCodes = await _fetchCompletedWindowCodes(
        status['currentWorkDate']?.toString(),
      );
      if (mounted) {
        setState(() {
          _status = status;
          _statusError = null;
          _completedWindowCodes = completedWindowCodes;
        });
        _notifyAttendanceDue();
      }
    } on AttendanceApiException catch (e) {
      if (_redirectIfAuthFailure(e)) return;
    } catch (_) {}

    await _loadPendingOnly();
    widget.onAttendanceChanged?.call();

    if (!_isTechnician &&
        OfficeReportScreen.isEnabled &&
        event['windowCode']?.toString() == 'leave' &&
        mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const OfficeReportScreen(hasLeaveCheckout: true),
        ),
      );
    }
  }

  // claude_prompt.txt (v171 -- Flutter Attendance Photo Persistence &
  // Retry Implementation, §1 "Mandatory User Flow" + §2 "Pending Request
  // Recovery"): the single handler for every normal attendance action
  // (Morning Check-In, Lunch Check-Out, Afternoon Check-In, Leave/
  // Check-Out) AND for resuming an already-in-progress one (the "Retry"
  // button, `_buildPrimaryAction`'s `valid` case, now calls this same
  // method rather than a separate standalone retry path) -- "submit for
  // the first time" and "resume an existing pending attempt" are the
  // exact same operation once a pending record exists, differing only in
  // which of steps 1-3 below are actually reached.
  //
  // §1's mandatory sequence, preserved exactly: tap -> open camera
  // immediately (unless resuming) -> capture -> upload -> persist
  // storageKey -> submit event with the SAME clientRequestId -> clear
  // only after confirmed success. `windowCode` is used only if this
  // genuinely starts a FRESH attempt (`AttendanceService.
  // beginOrResumeAttendanceAttempt` returns an existing record
  // unchanged, including its own already-stored windowCode, whenever one
  // is already pending -- this parameter is then simply ignored).
  Future<void> _checkIn({
    required String windowCode,
    bool allowMissingPhotoRetry = true,
  }) async {
    if (_actionInProgress) return;

    var shouldAutoReupload = false;
    setState(() {
      _actionInProgress = true;
      _actionError = null;
      _checkInStageLabel = AppStrings.t(
        'Preparing...',
        'กำลังเตรียมการ...',
        'Menyediakan...',
      );
    });

    try {
      final record = await AttendanceService.beginOrResumeAttendanceAttempt(
        windowCode: windowCode,
      );
      final uploadRequestId = record['uploadRequestId'] as String?;
      var photoFilePath = record['photoFilePath'] as String?;
      final existingPayload = record['payload'] as Map?;
      var storageKey = existingPayload?['selfieStorageKey'] as String?;

      // claude_prompt.txt (v171 §2 "If a pending request already has a
      // storageKey: skip camera and upload; retry submitting the same
      // Attendance Event"): the entire capture/upload block below is
      // skipped outright whenever a storageKey is already persisted.
      if (storageKey == null) {
        CapturedPhoto? photo;

        // claude_prompt.txt (v171 §2 "If a pending request with a saved
        // photo exists but no storageKey: resume uploading that same
        // photo"): never recaptures when a usable photo is already
        // available -- durably on disk (non-Web) or still held in memory
        // (Web, this screen session only).
        if (!kIsWeb && photoFilePath != null) {
          photo = await LocalPhotoStore.read(photoFilePath);
          if (photo == null) {
            // claude_prompt.txt (v171 §3 "Handling corrupted or missing
            // local photo files"): the stored path no longer resolves to
            // a usable file -- clear the stale reference so the
            // record accurately reflects "no photo yet" before falling
            // through to recapture; `clientRequestId`/`uploadRequestId`
            // are left untouched (no content has been captured yet for
            // either value to conflict with).
            photoFilePath = null;
            await AttendanceService.recordCapturedPhotoPath(null);
          }
        } else if (kIsWeb) {
          photo = _webInMemoryPhoto;
        }

        if (photo == null) {
          if (!mounted) return;
          setState(
            () => _checkInStageLabel = AppStrings.t(
              'Opening camera...',
              'กำลังเปิดกล้อง...',
              'Membuka kamera...',
            ),
          );
          final captured = await Navigator.of(context).push<CapturedPhoto>(
            MaterialPageRoute(builder: (_) => const AttendanceCameraScreen()),
          );
          // claude_prompt.txt (v171 §5 "Camera cancelled before capture:
          // cancel the provisional operation; no upload and no
          // Attendance Event"): `captured == null` covers both an
          // explicit cancel and a back-navigation. Nothing durable has
          // happened yet on this path (no photo recorded, no
          // storageKey), so the provisional record created above is
          // cleared entirely rather than left behind to incorrectly look
          // like "a check-in is waiting to be sent" on the next visit.
          if (captured == null) {
            await AttendanceService.clearProvisionalAttemptIfNoProgress();
            return;
          }
          final stampedBytes = await PhotoWatermarkService.applyWatermark(
            captured.bytes,
            timestamp: DateTime.now(),
            actionLabel: windowCode,
          );
          photo = CapturedPhoto(
            bytes: stampedBytes,
            fileName: captured.fileName,
            mimeType: identical(stampedBytes, captured.bytes)
                ? captured.mimeType
                : 'image/png',
          );

          if (kIsWeb) {
            _webInMemoryPhoto = photo;
          } else {
            photoFilePath = await LocalPhotoStore.save(uploadRequestId!, photo);
            await AttendanceService.recordCapturedPhotoPath(photoFilePath);
          }
        }

        if (!mounted) return;
        setState(
          () => _checkInStageLabel = AppStrings.t(
            'Uploading photo...',
            'กำลังอัปโหลดรูปภาพ...',
            'Memuat naik foto...',
          ),
        );

        try {
          storageKey = await AttendanceService.uploadAttendancePhoto(
            photo,
            uploadRequestId!,
          );
        } on AttendancePhotoUploadException catch (e) {
          if (!mounted) return;
          setState(() => _actionError = e.message);
          return;
        } on AttendanceApiException catch (e) {
          if (_redirectIfAuthFailure(e)) return;
          if (!mounted) return;
          setState(() => _actionError = _messageForApiException(e));
          return;
        }

        await AttendanceService.recordUploadedStorageKey(storageKey);
        if (kIsWeb) _webInMemoryPhoto = null;
      }

      if (!mounted) return;
      setState(
        () => _checkInStageLabel = AppStrings.t(
          'Submitting attendance...',
          'กำลังบันทึกเวลา...',
          'Menghantar kehadiran...',
        ),
      );

      final location = await LocationService.captureCurrentLocation();
      await AttendanceService.mergeFreshLocationIntoPendingRequest(
        latitude: location?.latitude,
        longitude: location?.longitude,
        accuracy: location?.accuracy,
      );
      final result = await AttendanceService.retryPendingAttendanceEvent();
      await _handleSubmissionResult(result);
    } on AttendanceApiException catch (e) {
      if (_redirectIfAuthFailure(e)) return;
      if (!mounted) return;
      if (AttendanceService.isMissingUploadedPhotoError(e)) {
        final canReupload =
            await AttendanceService.recoverFromMissingUploadedPhoto();
        await _loadPendingOnly();
        if (!mounted) return;
        if (canReupload && allowMissingPhotoRetry) {
          shouldAutoReupload = true;
        } else {
          setState(
            () => _actionError = AppStrings.t(
              'Previous photo expired on server. Please tap Check In to take a new photo.',
              'รูปภาพเดิมหมดอายุบนเซิร์ฟเวอร์ กรุณากดลงเวลาเพื่อถ่ายรูปใหม่',
              'Foto sebelum ini telah tamat tempoh di pelayan. Sila ketik Daftar Masuk untuk mengambil foto baharu.',
            ),
          );
        }
      } else {
        setState(() => _actionError = _messageForApiException(e));
        await _loadPendingOnly();
      }
    } on MalformedPendingRequestException catch (_) {
      await _loadPendingOnly();
    } on StateError catch (_) {
      await _loadPendingOnly();
    } catch (e) {
      if (!mounted) return;
      setState(() => _actionError = _genericErrorMessage(e));
    } finally {
      if (mounted) {
        setState(() {
          _actionInProgress = false;
          _checkInStageLabel = null;
        });
      }
    }

    if (shouldAutoReupload && mounted) {
      await _checkIn(
        windowCode: windowCode,
        allowMissingPhotoRetry: false,
      );
    }
  }

  Future<void> _discard() async {
    if (_actionInProgress) return;

    setState(() {
      _actionInProgress = true;
      _actionError = null;
    });

    try {
      final outcome = await AttendanceService.discardMalformedPendingRequest();
      if (!mounted) return;
      if (outcome == DiscardPendingRequestOutcome.busy) {
        setState(() {
          _actionError =
              'Another attendance action is already in progress. Please wait.';
        });
      }
      await _loadPendingOnly();
    } catch (e) {
      if (!mounted) return;
      setState(() => _actionError = _genericErrorMessage(e));
    } finally {
      if (mounted) setState(() => _actionInProgress = false);
    }
  }

  Future<void> _handleSubmissionResult(
    AttendanceSubmissionResult result,
  ) async {
    switch (result.outcome) {
      case AttendanceSubmissionOutcome.created:
      case AttendanceSubmissionOutcome.replay:
        await _refreshAfter(result.event!);
        break;
      case AttendanceSubmissionOutcome.pendingRequestExists:
      case AttendanceSubmissionOutcome.malformedPendingRequestDetected:
        await _loadPendingOnly();
        break;
      case AttendanceSubmissionOutcome.busy:
        if (!mounted) return;
        setState(() {
          _actionError =
              'Another attendance action is already in progress. Please wait.';
        });
        break;
    }
  }

  Future<void> _logout() async {
    if (_isTechnician) {
      final activeJob =
          _techData?.allActiveSessions.firstOrNull ??
          _techData?.breakSession ??
          _techData?.allPendingReportSessions.firstOrNull;
      if (activeJob != null) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            key: const Key('logout-warning-dialog'),
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.surface),
            ),
            title: Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  color: AppColors.warning,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    AppStrings.t(
                      'Action Locked',
                      'ไม่สามารถดำเนินการได้',
                      'Tindakan Dikunci',
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.neutral,
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              AppStrings.t(
                'Cannot log out while a job is active (${activeJob.jobCode}). Please Check Out and submit your work report first.',
                'ไม่สามารถออกจากระบบได้ระหว่างรับงาน (${activeJob.jobCode}) กรุณาเช็คเอาท์และส่งรายงานให้เรียบร้อยก่อน',
                'Tidak boleh log keluar semasa kerja aktif (${activeJob.jobCode}). Sila daftar keluar dan hantar laporan dahulu.',
              ),
              style: TextStyle(color: AppColors.textSecondary, height: 1.45),
            ),
            actions: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.neutral,
                  foregroundColor: AppColors.onNeutral,
                ),
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(AppStrings.t('OK', 'ตกลง', 'OK')),
              ),
            ],
          ),
        );
        return;
      }
    }

    bool hasPending = false;
    try {
      final pending = await AttendanceService.getPendingRequestForCurrentUser();
      hasPending = pending.state == PendingAttendanceRequestState.valid;
    } catch (_) {}
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.surface),
        ),
        title: Text(
          AppStrings.t('Log out?', 'ออกจากระบบหรือไม่?', 'Log keluar?'),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.neutral,
          ),
        ),
        content: Text(
          hasPending
              ? AppStrings.t(
                  'You have a pending check-in. Sign in to this account again to retry it.',
                  'คุณมีรายการลงเวลาที่รอส่ง กรุณาเข้าสู่บัญชีนี้อีกครั้งเพื่อส่งรายการ',
                  'Anda mempunyai daftar masuk tertunda. Log masuk semula ke akaun ini untuk mencuba lagi.',
                )
              : AppStrings.t(
                  'Are you sure you want to sign out of your account?',
                  'คุณต้องการออกจากระบบบัญชีนี้ใช่หรือไม่?',
                  'Adakah anda pasti mahu log keluar daripada akaun anda?',
                ),
          style: TextStyle(
            color: hasPending ? AppColors.error : AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppStrings.t('Cancel', 'ยกเลิก', 'Batal')),
          ),
          FilledButton(
            key: const Key('confirm-logout-button'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(AppStrings.t('Log Out', 'ออกจากระบบ', 'Log Keluar')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    TechnicianService.clearCachedDashboard();
    _breakAutoResumeTimer?.cancel();
    unawaited(WorkTimerNotificationService.cancel());
    unawaited(WorkTimerNotificationService.cancelPendingReportReminder());
    await AuthService.logout();

    if (!mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      sessionTransition(context, const LoginScreen()),
      (route) => false,
    );
  }

  bool _redirectIfAuthFailure(AttendanceApiException error) {
    final isAuthFailure =
        error.errorCode == 'AUTHENTICATION_REQUIRED' ||
        (error.errorCode == null && error.statusCode == 401);
    if (!isAuthFailure) return false;

    if (!mounted || _navigatingToLogin) return true;
    _navigatingToLogin = true;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
    return true;
  }

  String _messageForApiException(AttendanceApiException e) {
    switch (e.errorCode) {
      case 'VALIDATION_FAILED':
        return e.message;
      case 'PERMISSION_DENIED':
        return 'You do not have permission to perform this action.';
      case 'APP_ATTENDANCE_EMPLOYMENT_NOT_ELIGIBLE':
        return 'Your employment status does not allow attendance '
            'check-in. Contact your administrator if this is unexpected.';
      case 'APP_ATTENDANCE_EMPLOYEE_NOT_FOUND':
        return 'No employee record was found for your account. Contact '
            'your administrator.';
      case 'APP_ATTENDANCE_EMPLOYEE_CODE_MISSING':
        return 'Your account is not yet linked to a device user code. '
            'Contact your administrator.';
      case 'APP_ATTENDANCE_PENDING_CHECKOUT_ALREADY_RESOLVED':
        return 'This Leave checkout has already been resolved.';
      case 'APP_ATTENDANCE_NO_PENDING_CHECKOUT':
        return 'There is no Pending Checkout to confirm right now.';
      case 'APP_ATTENDANCE_PENDING_CHECKOUT_WORKDATE_MISMATCH':
        return 'The pending work date has changed. Please check the '
            'updated Pending Checkout below.';
      case 'APP_ATTENDANCE_CLIENT_REQUEST_ID_WORKDATE_MISMATCH':
        return 'This confirmation could not be matched to the correct '
            'work date. Please try again.';
      case 'APP_ATTENDANCE_INVALID_LEAVE_WINDOW_CONFIGURATION':
        return 'Pending Checkout cannot be processed because the Leave '
            'window configuration is invalid. Contact your administrator.';
      case 'APP_ATTENDANCE_LEAVE_WINDOW_MISSING_REFERENCE_TIME':
        return 'Pending Checkout cannot be processed because the Leave '
            'window has no configured reference time. Contact your '
            'administrator.';
      case 'INTERNAL_SERVER_ERROR':
        return 'A server error occurred. Please try again later.';
      // claude_prompt.txt (v171 §5 "HTTP 409
      // ATTENDANCE_PHOTO_UPLOAD_LEASE_HELD: ... show a clear retry
      // message"): the Backend's v170 idempotency implementation's
      // "another worker currently owns this upload identity's lease"
      // signal -- surfaced here exactly like every other errorCode this
      // switch already translates, no new exception-handling machinery
      // needed.
      case 'ATTENDANCE_PHOTO_UPLOAD_LEASE_HELD':
        return 'This attendance photo is still being processed from a '
            'previous attempt. Please wait a moment and try again.';
      default:
        return e.message.isNotEmpty
            ? e.message
            : 'Something went wrong (${e.statusCode}).';
    }
  }

  String _genericErrorMessage(Object e) => AppStrings.friendlyError(e);

  String _gpsWarningSuffix(CapturedLocation? location) {
    if (location != null) return '';
    return AppStrings.t(
      ' (GPS unavailable — check Location settings)',
      ' (จับพิกัด GPS ไม่ได้ — กรุณาเปิด Location)',
      ' (GPS tidak tersedia — semak tetapan Lokasi)',
    );
  }

  int? _positiveMinutes(dynamic value) {
    if (value is num && value > 0) return value.round();
    return null;
  }

  String _notCountedMessage(String reason) {
    switch (reason) {
      case 'duplicate_in_window':
        return 'Attendance for this time window has already been recorded.';
      case 'outside_window':
        return 'This submission is outside the allowed attendance window.';
      default:
        return reason;
    }
  }

  String _greeting() {
    final hour = DateTime.now().toUtc().add(const Duration(hours: 7)).hour;
    final name = _userName;
    final who = (name == null || name.isEmpty)
        ? ''
        : (AppStrings.isThai
              ? ' คุณ ${name.split(' ').first}'
              : ', ${name.split(' ').first}');
    if (hour < 12) {
      return AppStrings.isThai ? 'สวัสดีตอนเช้า$who' : 'Good morning$who';
    }
    if (hour < 17) {
      return AppStrings.isThai ? 'สวัสดีตอนบ่าย$who' : 'Good afternoon$who';
    }
    return AppStrings.isThai ? 'สวัสดีตอนเย็น$who' : 'Good evening$who';
  }

  String _formatDate(String? isoWorkDate) {
    if (isoWorkDate != null) {
      try {
        final date = DateTime.parse(isoWorkDate);
        return AppStrings.formatFullDate(date);
      } catch (_) {
        return isoWorkDate;
      }
    }
    final bangkokNow = DateTime.now().toUtc().add(const Duration(hours: 7));
    return AppStrings.formatFullDate(bangkokNow);
  }

  static String _twoDigits(int value) => value.toString().padLeft(2, '0');

  String _formatScannedAt(String? raw) {
    if (raw == null) return '-';
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    final bangkok = parsed.toUtc().add(const Duration(hours: 7));
    final time =
        '${_twoDigits(bangkok.hour)}:${_twoDigits(bangkok.minute)}:${_twoDigits(bangkok.second)}';
    return '${AppStrings.formatShortDate(bangkok)} $time';
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = AppBreakpoints.isDesktop(context);
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Scaffold(
      backgroundColor: AppColors.primary,
      appBar: isDesktop ? _desktopAppBar(context) : _mobileAppBar(context),
      body: AnimatedSwitcher(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 220),
        child: _loading
            ? const Center(
                key: ValueKey('attendance-loading'),
                child: MarinePortholeLoader(size: 68),
              )
            : SafeArea(
                key: const ValueKey('attendance-content'),
                top: false,
                child: isDesktop
                    ? _desktopLayout(context)
                    : _mobileLayout(context),
              ),
      ),
    );
  }

  AppBar _desktopAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.neutral,
      iconTheme: IconThemeData(color: AppColors.neutral),
      title: Text(
        _isTechnicianWorkbench
            ? AppStrings.t('Technician', 'งานช่าง', 'Juruteknik')
            : AppStrings.t('Attendance', 'ลงเวลา'),
        style: TextStyle(color: AppColors.neutral, fontWeight: FontWeight.w700),
      ),
      actions: [
        if (_isTechnicianMode)
          IconButton(
            key: const Key('open-technician-schedule-button'),
            tooltip: AppStrings.t('Work Schedule', 'ตารางงานช่าง', 'Jadual Kerja'),
            onPressed: _openTechnicianSchedule,
            icon: const Icon(Icons.calendar_month_rounded),
          ),
        const NotificationBellButton(),
        IconButton(
          tooltip: AppStrings.t('Refresh', 'รีเฟรช'),
          onPressed: _loading ? null : () => _loadInitial(userTriggered: true),
          icon: AnimatedRotation(
            turns: _refreshIconTurns,
            duration: const Duration(milliseconds: 550),
            curve: Curves.easeOutCubic,
            child: const Icon(Icons.refresh),
          ),
        ),
        IconButton(
          tooltip: AppStrings.t('Profile', 'โปรไฟล์'),
          onPressed: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const ProfileScreen())),
          icon: const Icon(Icons.person_outline),
        ),
        IconButton(
          tooltip: AppStrings.t('Sign out', 'ออกจากระบบ'),
          onPressed: _logout,
          icon: const Icon(Icons.logout),
        ),
      ],
    );
  }

  AppBar _mobileAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.primary,
      elevation: 0,
      iconTheme: IconThemeData(color: AppColors.neutral),
      leading: widget.onOpenDrawer != null
          ? IconButton(
              key: const Key('open-quick-drawer-button'),
              tooltip: AppStrings.t('Menu', 'เมนู', 'Menu'),
              onPressed: widget.onOpenDrawer,
              icon: const Icon(Icons.menu_rounded),
            )
          : null,
      title: Text(
        _isTechnicianWorkbench
            ? AppStrings.t('Technician', 'งานช่าง', 'Juruteknik')
            : AppStrings.t('Attendance', 'ลงเวลา'),
      ),
      actions: [
        if (_isTechnicianMode)
          IconButton(
            key: const Key('open-technician-schedule-button'),
            tooltip: AppStrings.t('Work Schedule', 'ตารางงานช่าง', 'Jadual Kerja'),
            onPressed: _openTechnicianSchedule,
            icon: const Icon(Icons.calendar_month_rounded),
          ),
        const NotificationBellButton(),
        IconButton(
          tooltip: AppStrings.t('Refresh', 'รีเฟรช'),
          onPressed: _loading ? null : () => _loadInitial(userTriggered: true),
          icon: AnimatedRotation(
            turns: _refreshIconTurns,
            duration: const Duration(milliseconds: 550),
            curve: Curves.easeOutCubic,
            child: const Icon(Icons.refresh),
          ),
        ),
        PopupMenuButton<_AccountMenuAction>(
          tooltip: AppStrings.t('Account', 'บัญชี'),
          icon: Icon(Icons.person_outline, color: AppColors.neutral),
          color: AppColors.primary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          onSelected: (action) {
            switch (action) {
              case _AccountMenuAction.profile:
                if (widget.onOpenProfile != null) {
                  widget.onOpenProfile!();
                } else {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ProfileScreen()),
                  );
                }
                break;
              case _AccountMenuAction.signOut:
                _logout();
                break;
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: _AccountMenuAction.profile,
              height: 48,
              child: Row(
                children: [
                  Icon(Icons.person_outline, color: AppColors.neutral),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    AppStrings.t('Profile', 'โปรไฟล์'),
                    style: TextStyle(color: AppColors.neutral),
                  ),
                ],
              ),
            ),
            PopupMenuItem(
              value: _AccountMenuAction.signOut,
              height: 48,
              child: Row(
                children: [
                  Icon(Icons.logout, color: AppColors.neutral),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    AppStrings.t('Sign out', 'ออกจากระบบ'),
                    style: TextStyle(color: AppColors.neutral),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _mobileLayout(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.secondary,
      onRefresh: () => _loadInitial(userTriggered: true),
      child: SingleChildScrollView(
        primary: true,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 4, 16, appTabBottomPadding(context)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _mobileHeroClockCard(context),
            const SizedBox(height: AppSpacing.lg),
            _mobileActionZone(context),
            const SizedBox(height: AppSpacing.lg),
            _mobileActivitySheet(context),
          ],
        ),
      ),
    );
  }

  /// Compact Deep Navy ambient hero card pairing greeting, status, and live clock.
  Widget _mobileHeroClockCard(BuildContext context) {
    final windowCode = _status?['currentWindowCode']?.toString();
    final windowInfo = windowCode == null
        ? null
        : _windowDisplayInfo[windowCode];
    final windowLabel = windowCode == null
        ? AppStrings.t('No active window', 'ไม่อยู่ในช่วงเวลาสแกน')
        : (windowInfo != null
              ? AppStrings.scanWindowLabel(windowInfo.label)
              : 'Unrecognized window ($windowCode)');
    final isOpen = windowInfo != null;

    return AmbientPanel(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _greeting(),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _formatDate(_status?['currentWorkDate']?.toString()),
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.onNeutralMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (_isTechnician)
                const TechnicianRoleBadge()
              else if (_status != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isOpen
                        ? AppColors.secondary.withValues(alpha: 0.22)
                        : Colors.white.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(
                      color: isOpen
                          ? AppColors.secondary.withValues(alpha: 0.55)
                          : Colors.white.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.schedule,
                        size: 13,
                        color: isOpen
                            ? AppColors.secondary
                            : AppColors.onNeutralMuted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        windowLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isOpen
                              ? AppColors.secondary
                              : AppColors.onNeutralMuted,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              LiveClock(
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  color: Colors.white,
                  fontSize: 34,
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                AppStrings.t('BANGKOK TIME', 'เวลาประเทศไทย'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onNeutralMuted,
                  letterSpacing: AppStrings.isThai ? 0 : 0.8,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  bool get _hasScannedAttendanceToday {
    if (_completedWindowCodes.isNotEmpty) return true;
    if (_techData != null && _techData!.completedWindows.isNotEmpty) {
      return true;
    }
    final workDate = _status?['currentWorkDate']?.toString();
    bool isTodayEvent(dynamic raw) {
      if (raw is! Map || raw.isEmpty) return false;
      if (workDate == null || workDate.isEmpty) return true;
      final evWorkDate = raw['workDate']?.toString();
      if (evWorkDate != null && evWorkDate.isNotEmpty) {
        return evWorkDate == workDate;
      }
      final scannedAt = raw['scannedAt']?.toString();
      if (scannedAt != null && scannedAt.isNotEmpty) {
        return scannedAt.startsWith(workDate);
      }
      return false;
    }

    return isTodayEvent(_status?['latestCountedEvent']) ||
        isTodayEvent(_status?['latestEvent']);
  }

  Future<void> _technicianCheckIn({TechnicianJob? jobOverride}) async {
    final job = jobOverride ?? _selectedTechJob;
    if (_actionInProgress || job == null || !job.isSelectableForCheckIn) return;
    if (_techData?.hasPendingReport ?? false) return;
    if (_techData?.activeJobIds.contains(job.id) ?? false) return;
    final hasExistingActive = _techData?.hasActiveSession ?? false;
    final alreadyClockedIn = _hasScannedAttendanceToday || hasExistingActive;
    final shouldRecordAttendance = !_hasScannedAttendanceToday && !hasExistingActive;
    if (job.status.trim().toLowerCase() == 'in_progress') {
      final bkk = DateTime.now().toUtc().add(const Duration(hours: 7));
      if (bkk.hour < 8) {
        setState(() {
          _actionError = AppStrings.t(
            'In-progress jobs can be continued after 08:00 (Bangkok time).',
            'งานที่กำลังทำสามารถกดทำต่อได้หลัง 08:00 น. (เวลาไทย)',
            'Kerja sedang berjalan boleh disambung selepas 08:00.',
          );
        });
        return;
      }
    }

    final windowCode =
        _techData?.nextWindowCode == 'afternoon_in'
            ? 'afternoon_in'
            : 'morning_in';

    setState(() {
      _actionInProgress = true;
      _actionError = null;
      _checkInStageLabel = AppStrings.t(
        'Opening camera...',
        'กำลังเปิดกล้อง...',
        'Membuka kamera...',
      );
    });

    try {
      final captured = await Navigator.of(context).push<CapturedPhoto>(
        MaterialPageRoute(builder: (_) => const AttendanceCameraScreen()),
      );
      if (captured == null || !mounted) return;

      setState(
        () => _checkInStageLabel = AppStrings.t(
          'Uploading photo...',
          'กำลังอัปโหลดรูปภาพ...',
          'Memuat naik foto...',
        ),
      );
      final uploadId = const Uuid().v4();
      final storageKey = await AttendanceService.uploadAttendancePhoto(
        captured,
        uploadId,
      );

      if (!mounted) return;
      setState(
        () => _checkInStageLabel = alreadyClockedIn
            ? AppStrings.t(
                'Recording GPS & starting job...',
                'กำลังบันทึกพิกัด GPS และเริ่มงาน...',
                'Merekod GPS & memulakan kerja...',
              )
            : AppStrings.t(
                'Recording GPS & check-in...',
                'กำลังบันทึกพิกัด GPS และเช็คอิน...',
                'Merekod GPS & daftar masuk...',
              ),
      );
      final location = await LocationService.captureCurrentLocation();

      await TechnicianService.checkIn(
        jobId: job.id,
        jobSource: job.jobSource,
        windowCode: windowCode,
        latitude: location?.latitude,
        longitude: location?.longitude,
        accuracy: location?.accuracy,
        photoStorageKey: storageKey,
        recordAttendance: shouldRecordAttendance,
      );
      if (shouldRecordAttendance) {
        widget.onAttendanceChanged?.call();
      }

      if (!mounted) return;
      DynamicIslandToast.show(
        context,
        tone: DynamicIslandTone.success,
        badge: alreadyClockedIn
            ? AppStrings.t('STARTED', 'เริ่มงานแล้ว', 'DIMULAKAN')
            : AppStrings.t('CHECKED IN', 'เช็คอินแล้ว', 'DAFTAR MASUK'),
        title: job.jobCode,
        subtitle: alreadyClockedIn
            ? '${AppStrings.t('Started job ${job.jobCode}', 'เริ่มงาน ${job.jobCode} เรียบร้อยแล้ว', 'Kerja ${job.jobCode} dimulakan')}${_gpsWarningSuffix(location)}'
            : '${AppStrings.t('Checked in to ${job.jobCode}', 'เช็คอินงาน ${job.jobCode} เรียบร้อยแล้ว', 'Berjaya daftar masuk ke ${job.jobCode}')}${_gpsWarningSuffix(location)}',
      );
      await _loadInitial();
    } catch (e) {
      if (!mounted) return;
      if (e is TechnicianApiException && e.statusCode == 409) {
        final serverDetail = e.message.trim();
        await _loadInitial();
        if (!mounted) return;
        final baseMsg = AppStrings.t(
          'The server reported a conflict. Refresh and check the job status before trying again.',
          'ระบบแจ้งว่าสถานะงานขัดแย้งกัน กรุณารีเฟรชและตรวจสอบสถานะงานก่อนลองอีกครั้ง',
          'Pelayan melaporkan konflik. Muat semula dan semak status kerja sebelum mencuba lagi.',
        );
        setState(
          () => _actionError =
              serverDetail.isNotEmpty ? '$baseMsg\n($serverDetail)' : baseMsg,
        );
      } else {
        setState(() => _actionError = _genericErrorMessage(e));
      }
    } finally {
      if (mounted) {
        setState(() {
          _actionInProgress = false;
          _checkInStageLabel = null;
        });
      }
    }
  }

  Widget _buildJobProgressSelector({
    required String selectedJobStatus,
    required ValueChanged<String> onSelected,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _jobProgressCard(
              key: const Key('checkout-status-in-progress'),
              selected: selectedJobStatus == 'in_progress',
              accentColor: AppColors.secondary,
              activeIconFg: const Color(0xFF0A2433),
              icon: Icons.timelapse_rounded,
              title: AppStrings.t(
                'In Progress',
                'กำลังทำต่อ',
                'Sedang Berjalan',
              ),
              subtitle: AppStrings.t(
                'Continue next shift',
                'ทำต่อกะถัดไป',
                'Sambung syif seterusnya',
              ),
              onTap: () => onSelected('in_progress'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _jobProgressCard(
              key: const Key('checkout-status-completed'),
              selected: selectedJobStatus == 'completed',
              accentColor: AppColors.success,
              activeIconFg: Colors.white,
              icon: Icons.task_alt_rounded,
              title: AppStrings.t(
                'Completed',
                'งานเสร็จแล้ว',
                'Selesai',
              ),
              subtitle: AppStrings.t(
                'Finish & close job',
                'ปิดจบใบงานนี้',
                'Tutup arahan kerja',
              ),
              onTap: () => onSelected('completed'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _jobProgressCard({
    required Key key,
    required bool selected,
    required Color accentColor,
    required Color activeIconFg,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: key,
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 96),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: selected
                  ? accentColor.withValues(alpha: 0.14)
                  : AppColors.primary,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? accentColor : AppColors.cardBorder,
                width: selected ? 2.2 : 1.2,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: accentColor.withValues(alpha: 0.22),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    AnimatedContainer(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: selected
                            ? accentColor
                            : AppColors.surface,
                        shape: BoxShape.circle,
                        border: selected
                            ? null
                            : Border.all(color: AppColors.cardBorder),
                      ),
                      child: Icon(
                        icon,
                        size: 20,
                        color: selected
                            ? activeIconFg
                            : AppColors.textSecondary,
                      ),
                    ),
                    const Spacer(),
                    AnimatedScale(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      scale: selected ? 1.0 : 0.7,
                      child: AnimatedOpacity(
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 160),
                        opacity: selected ? 1.0 : 0.25,
                        child: Icon(
                          selected
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 22,
                          color: selected
                              ? accentColor
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neutral,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? AppColors.neutral.withValues(alpha: 0.78)
                        : AppColors.textSecondary,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void Function(String stage) _showCheckoutLoadingDialog({
    required String title,
    required String initialStage,
    required void Function(VoidCallback close) registerCloser,
  }) {
    final stageNotifier = ValueNotifier<String>(initialStage);
    var open = true;
    void close() {
      if (!open) return;
      open = false;
      if (mounted) {
        final nav = Navigator.of(context, rootNavigator: true);
        if (nav.canPop()) {
          nav.pop();
        }
      }
      stageNotifier.dispose();
    }

    registerCloser(close);
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        useRootNavigator: true,
        builder: (_) => PopScope(
          canPop: false,
          child: AlertDialog(
            key: const Key('checkout-loading-dialog'),
            backgroundColor: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.surface),
            ),
            contentPadding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 40,
                  height: 40,
                  child: CircularProgressIndicator(
                    strokeWidth: 3.2,
                    color: AppColors.secondary,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neutral,
                  ),
                ),
                const SizedBox(height: 6),
                ValueListenableBuilder<String>(
                  valueListenable: stageNotifier,
                  builder: (_, stage, _) => Text(
                    stage,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return (String nextStage) {
      if (open) stageNotifier.value = nextStage;
    };
  }

  Future<void> _technicianCheckOut({
    TechnicianWorkSession? sessionOverride,
  }) async {
    final active = sessionOverride ?? _techData?.activeSession;
    if (_actionInProgress || active == null) return;

    final autoWindow =
        _techData?.nextWindowCode == 'leave' ? 'leave' : 'lunch_out';
    final periodLabel = autoWindow == 'leave'
        ? AppStrings.t(
            'End of Day (Leave)',
            'ออกงานเย็น (Leave)',
            'Tamat Kerja (Pulang)',
          )
        : AppStrings.t(
            'Lunch Break Out',
            'พักเที่ยง (Lunch Out)',
            'Rehat Tengah Hari',
          );
    String selectedJobStatus = 'in_progress';

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.hero),
        ),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.cardBorder,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppStrings.t(
                          'Check Out · ${active.jobCode}',
                          'เช็คเอาท์ · ${active.jobCode}',
                          'Daftar Keluar · ${active.jobCode}',
                        ),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.neutral,
                        ),
                      ),
                    ),
                    StatusChip(
                      label: periodLabel,
                      variant: ChipVariant.active,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  AppStrings.t(
                    'Job Progress',
                    'สถานะงาน',
                    'Status Kerja',
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: AppColors.neutral,
                  ),
                ),
                const SizedBox(height: 10),
                _buildJobProgressSelector(
                  selectedJobStatus: selectedJobStatus,
                  onSelected: (value) =>
                      setSheetState(() => selectedJobStatus = value),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.neutral,
                    foregroundColor: AppColors.onNeutral,
                    minimumSize: const Size(0, 54),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  icon: const Icon(Icons.camera_alt_outlined, size: 20),
                  label: Text(
                    AppStrings.t(
                      'Take Photo & Check Out',
                      'ถ่ายรูปและเช็คเอาท์',
                      'Ambil Foto & Daftar Keluar',
                    ),
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop(true),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    final checkInDt = DateTime.tryParse(active.checkInAt);
    final elapsedMinutes = checkInDt == null
        ? null
        : DateTime.now().difference(checkInDt).inMinutes;
    if (elapsedMinutes != null && elapsedMinutes >= 0 && elapsedMinutes < 5) {
      final proceedEarly = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            AppStrings.t(
              'Checked In Just Now',
              'เพิ่งสแกนเข้างานไปไม่ถึง 5 นาที',
              'Baru Sahaja Daftar Masuk',
            ),
          ),
          content: Text(
            AppStrings.t(
              'You checked into ${active.jobCode} less than 5 minutes ago. Are you sure you want to check out now?',
              'คุณเพิ่งเช็คอินงาน ${active.jobCode} ไปเมื่อสักครู่ ยืนยันว่าต้องการเช็คเอาท์ทันทีหรือไม่?',
              'Anda baru daftar masuk ${active.jobCode}. Pasti mahu daftar keluar?',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(AppStrings.t('Stay On Site', 'ทำต่อ', 'Teruskan')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(AppStrings.t('Check Out', 'ยืนยันเช็คเอาท์', 'Daftar Keluar')),
            ),
          ],
        ),
      );
      if (proceedEarly != true || !mounted) return;
    }

    setState(() {
      _actionInProgress = true;
      _actionError = null;
      _checkInStageLabel = AppStrings.t(
        'Opening camera...',
        'กำลังเปิดกล้อง...',
        'Membuka kamera...',
      );
    });

    VoidCallback? closeLoading;
    void Function(String)? updateLoading;
    try {
      final captured = await Navigator.of(context).push<CapturedPhoto>(
        MaterialPageRoute(builder: (_) => const AttendanceCameraScreen()),
      );
      if (captured == null || !mounted) return;

      final uploadStage = AppStrings.t(
        'Uploading photo...',
        'กำลังอัปโหลดรูปภาพ...',
        'Memuat naik foto...',
      );
      setState(() => _checkInStageLabel = uploadStage);
      updateLoading = _showCheckoutLoadingDialog(
        title: AppStrings.t(
          'Ending ${active.jobCode}',
          'กำลังจบงาน ${active.jobCode}',
          'Menamatkan ${active.jobCode}',
        ),
        initialStage: uploadStage,
        registerCloser: (close) => closeLoading = close,
      );
      final uploadId = const Uuid().v4();
      final storageKey = await AttendanceService.uploadAttendancePhoto(
        captured,
        uploadId,
      );

      if (!mounted) return;
      final gpsStage = AppStrings.t(
        'Recording GPS & check-out...',
        'กำลังบันทึกพิกัด GPS และเช็คเอาท์...',
        'Merekod GPS & daftar keluar...',
      );
      setState(() => _checkInStageLabel = gpsStage);
      updateLoading(gpsStage);
      final location = await LocationService.captureCurrentLocation();

      final outRes = await TechnicianService.checkOut(
        sessionId: active.id,
        windowCode: autoWindow,
        jobStatus: selectedJobStatus,
        latitude: location?.latitude,
        longitude: location?.longitude,
        accuracy: location?.accuracy,
        photoStorageKey: storageKey,
      );

      if (!mounted) return;
      final openStage = AppStrings.t(
        'Opening report...',
        'กำลังเปิดหน้ารายงาน...',
        'Membuka laporan...',
      );
      updateLoading(openStage);
      final outSessionMap = outRes['session'] as Map<String, dynamic>?;
      final completedSession = TechnicianWorkSession(
        id: active.id,
        jobId: active.jobId,
        jobSource: active.jobSource,
        jobCode: active.jobCode,
        jobTitle: active.jobTitle,
        vesselName: active.vesselName,
        status: 'completed',
        checkInAt: active.checkInAt,
        checkOutAt:
            outSessionMap?['checkOutAt']?.toString() ??
            DateTime.now().toIso8601String(),
        durationMinutes: outSessionMap?['durationMinutes'] is num
            ? (outSessionMap!['durationMinutes'] as num).toDouble()
            : active.durationMinutes,
        checkInLatitude: active.checkInLatitude,
        checkInLongitude: active.checkInLongitude,
        checkOutLatitude: location?.latitude,
        checkOutLongitude: location?.longitude,
        checkInSelfieStorageKey: active.checkInSelfieStorageKey,
        checkOutSelfieStorageKey: storageKey,
        jobStatusAtCheckout: selectedJobStatus,
      );

      closeLoading?.call();
      closeLoading = null;
      setState(() {
        _actionInProgress = false;
        _checkInStageLabel = null;
      });
      if (location == null) {
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 3),
              behavior: SnackBarBehavior.floating,
              content: Text(
                AppStrings.t(
                  'Checked out without GPS coordinates — please check Location settings.',
                  'เช็คเอาท์แล้วแต่จับพิกัด GPS ไม่ได้ — กรุณาเปิด Location',
                  'Daftar keluar tanpa GPS — sila semak tetapan Lokasi.',
                ),
              ),
            ),
          );
      }
      await _openTechnicianReport(completedSession);
    } catch (e) {
      closeLoading?.call();
      closeLoading = null;
      if (!mounted) return;
      setState(() => _actionError = _genericErrorMessage(e));
    } finally {
      closeLoading?.call();
      closeLoading = null;
      if (mounted) {
        setState(() {
          _actionInProgress = false;
          _checkInStageLabel = null;
        });
      }
    }
  }

  Future<void> _technicianCheckOutAll() async {
    final sessions =
        _techData?.allActiveSessions ?? const <TechnicianWorkSession>[];
    if (_actionInProgress || sessions.length < 2) return;

    final autoWindow =
        _techData?.nextWindowCode == 'leave' ? 'leave' : 'lunch_out';
    final periodLabel = autoWindow == 'leave'
        ? AppStrings.t(
            'End of Day (Leave)',
            'ออกงานเย็น (Leave)',
            'Tamat Kerja (Pulang)',
          )
        : AppStrings.t(
            'Lunch Break Out',
            'พักเที่ยง (Lunch Out)',
            'Rehat Tengah Hari',
          );
    final jobStatuses = <String, String>{
      for (final s in sessions) s.id: 'in_progress',
    };

    final statuses = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.hero),
        ),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.cardBorder,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppStrings.t(
                          'End All Jobs (${sessions.length})',
                          'จบงานทั้งหมด (${sessions.length} งาน)',
                          'Tamat Semua Kerja (${sessions.length})',
                        ),
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.neutral,
                        ),
                      ),
                    ),
                    StatusChip(
                      label: periodLabel,
                      variant: ChipVariant.active,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  AppStrings.t(
                    'Select status for each job, then take a separate check-out photo for each job.',
                    'เลือกสถานะของแต่ละงาน จากนั้นถ่ายรูปจบงานแยกทีละงาน',
                    'Pilih status bagi setiap kerja, kemudian ambil foto daftar keluar berasingan untuk setiap kerja.',
                  ),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < sessions.length; i++) ...[
                  Builder(
                    builder: (_) {
                      final s = sessions[i];
                      final current = jobStatuses[s.id] ?? 'in_progress';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.neutral,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.pill,
                                    ),
                                  ),
                                  child: Text(
                                    '#${i + 1}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.onNeutral,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    s.jobCode,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.neutral,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (s.jobTitle.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                s.jobTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 38),
                                      backgroundColor: current == 'in_progress'
                                          ? AppColors.secondary.withValues(
                                              alpha: 0.18,
                                            )
                                          : AppColors.surface,
                                      foregroundColor: AppColors.neutral,
                                      side: BorderSide(
                                        color: current == 'in_progress'
                                            ? AppColors.secondary
                                            : AppColors.cardBorder,
                                        width: current == 'in_progress'
                                            ? 1.8
                                            : 1,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                      ),
                                    ),
                                    onPressed: () => setSheetState(
                                      () => jobStatuses[s.id] = 'in_progress',
                                    ),
                                    child: Text(
                                      AppStrings.t(
                                        'In Progress',
                                        'กำลังทำ',
                                        'Sedang Berjalan',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 38),
                                      backgroundColor: current == 'completed'
                                          ? AppColors.success.withValues(
                                              alpha: 0.16,
                                            )
                                          : AppColors.surface,
                                      foregroundColor: current == 'completed'
                                          ? AppColors.success
                                          : AppColors.neutral,
                                      side: BorderSide(
                                        color: current == 'completed'
                                            ? AppColors.success
                                            : AppColors.cardBorder,
                                        width: current == 'completed' ? 1.8 : 1,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                      ),
                                    ),
                                    onPressed: () => setSheetState(
                                      () => jobStatuses[s.id] = 'completed',
                                    ),
                                    child: Text(
                                      AppStrings.t(
                                        'Completed',
                                        'เสร็จสิ้น',
                                        'Selesai',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 10),
                FilledButton.icon(
                  key: const Key('confirm-end-all-jobs-button'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.neutral,
                    foregroundColor: AppColors.onNeutral,
                    minimumSize: const Size(0, 54),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  icon: const Icon(Icons.camera_alt_outlined, size: 20),
                  label: Text(
                    AppStrings.t(
                      'Take Photos & End All (${sessions.length})',
                      'ถ่ายรูปแยกและจบงานทั้งหมด (${sessions.length})',
                      'Ambil Foto & Tamat Semua (${sessions.length})',
                    ),
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop(jobStatuses),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (statuses == null || !mounted) return;

    setState(() {
      _actionInProgress = true;
      _actionError = null;
      _checkInStageLabel = AppStrings.t(
        'Opening camera...',
        'กำลังเปิดกล้อง...',
        'Membuka kamera...',
      );
    });

    final completedSessions = <TechnicianWorkSession>[];
    final failedCodes = <String>[];
    Object? lastError;
    VoidCallback? closeAllLoading;
    void Function(String)? updateAllLoading;

    try {
      final capturedPhotos = <String, CapturedPhoto>{};
      for (var i = 0; i < sessions.length; i++) {
        final s = sessions[i];
        if (!mounted) return;
        setState(
          () => _checkInStageLabel = AppStrings.t(
            'Opening camera ${i + 1}/${sessions.length} · ${s.jobCode}...',
            'กำลังเปิดกล้อง ${i + 1}/${sessions.length} · ${s.jobCode}...',
            'Membuka kamera ${i + 1}/${sessions.length} · ${s.jobCode}...',
          ),
        );
        final captured = await Navigator.of(context).push<CapturedPhoto>(
          MaterialPageRoute(
            builder: (_) => AttendanceCameraScreen(
              titleLabel: '${i + 1}/${sessions.length} · ${s.jobCode}',
            ),
          ),
        );
        if (captured == null || !mounted) {
          if (capturedPhotos.isNotEmpty && mounted) {
            ScaffoldMessenger.of(context)
              ..clearSnackBars()
              ..showSnackBar(
                SnackBar(
                  behavior: SnackBarBehavior.floating,
                  content: Text(
                    AppStrings.t(
                      'Cancelled ending all jobs.',
                      'ยกเลิกการจบงานทั้งหมดแล้ว',
                      'Menamatkan semua kerja dibatalkan.',
                    ),
                  ),
                ),
              );
          }
          return;
        }
        capturedPhotos[s.id] = captured;
      }

      if (!mounted) return;
      final gpsStage = AppStrings.t(
        'Recording GPS & ending all jobs...',
        'กำลังบันทึกพิกัด GPS และจบงานทั้งหมด...',
        'Merekod GPS & menamatkan semua kerja...',
      );
      setState(() => _checkInStageLabel = gpsStage);
      updateAllLoading = _showCheckoutLoadingDialog(
        title: AppStrings.t(
          'Ending All Jobs (${sessions.length})',
          'กำลังจบงานทั้งหมด (${sessions.length} งาน)',
          'Menamatkan Semua Kerja (${sessions.length})',
        ),
        initialStage: gpsStage,
        registerCloser: (close) => closeAllLoading = close,
      );
      final location = await LocationService.captureCurrentLocation();

      for (var i = 0; i < sessions.length; i++) {
        final s = sessions[i];
        final jobStatus = statuses[s.id] ?? 'in_progress';
        final photo = capturedPhotos[s.id]!;
        final uploadStage = AppStrings.t(
          'Uploading photo ${i + 1}/${sessions.length} · ${s.jobCode}...',
          'กำลังอัปโหลดรูป ${i + 1}/${sessions.length} · ${s.jobCode}...',
          'Memuat naik foto ${i + 1}/${sessions.length} · ${s.jobCode}...',
        );
        if (mounted) {
          setState(() => _checkInStageLabel = uploadStage);
          updateAllLoading(uploadStage);
        }
        try {
          final storageKey = await AttendanceService.uploadAttendancePhoto(
            photo,
            const Uuid().v4(),
          );
          final stepStage = AppStrings.t(
            'Ending ${i + 1}/${sessions.length} · ${s.jobCode}...',
            'กำลังจบงาน ${i + 1}/${sessions.length} · ${s.jobCode}...',
            'Menamatkan ${i + 1}/${sessions.length} · ${s.jobCode}...',
          );
          if (mounted) {
            setState(() => _checkInStageLabel = stepStage);
            updateAllLoading(stepStage);
          }
          final outRes = await TechnicianService.checkOut(
            sessionId: s.id,
            windowCode: autoWindow,
            jobStatus: jobStatus,
            latitude: location?.latitude,
            longitude: location?.longitude,
            accuracy: location?.accuracy,
            photoStorageKey: storageKey,
          );
          final outSessionMap = outRes['session'] as Map<String, dynamic>?;
          completedSessions.add(
            TechnicianWorkSession(
              id: s.id,
              jobId: s.jobId,
              jobSource: s.jobSource,
              jobCode: s.jobCode,
              jobTitle: s.jobTitle,
              vesselName: s.vesselName,
              status: 'completed',
              checkInAt: s.checkInAt,
              checkOutAt:
                  outSessionMap?['checkOutAt']?.toString() ??
                  DateTime.now().toIso8601String(),
              durationMinutes: outSessionMap?['durationMinutes'] is num
                  ? (outSessionMap!['durationMinutes'] as num).toDouble()
                  : s.durationMinutes,
              checkInLatitude: s.checkInLatitude,
              checkInLongitude: s.checkInLongitude,
              checkOutLatitude: location?.latitude,
              checkOutLongitude: location?.longitude,
              checkInSelfieStorageKey: s.checkInSelfieStorageKey,
              checkOutSelfieStorageKey: storageKey,
              jobStatusAtCheckout: jobStatus,
            ),
          );
        } catch (e) {
          failedCodes.add(s.jobCode);
          lastError = e;
        }
      }
      if (mounted) {
        updateAllLoading(
          AppStrings.t(
            'Preparing reports...',
            'กำลังเตรียมหน้ารายงาน...',
            'Menyediakan laporan...',
          ),
        );
      }
    } catch (e) {
      closeAllLoading?.call();
      closeAllLoading = null;
      if (!mounted) return;
      setState(() => _actionError = _genericErrorMessage(e));
      return;
    } finally {
      closeAllLoading?.call();
      closeAllLoading = null;
      if (mounted) {
        setState(() {
          _actionInProgress = false;
          _checkInStageLabel = null;
        });
      }
    }

    if (!mounted) return;
    if (completedSessions.isEmpty) {
      setState(
        () => _actionError = lastError != null
            ? _genericErrorMessage(lastError)
            : AppStrings.t(
                'Failed to end jobs. Please try again.',
                'ไม่สามารถจบงานได้ กรุณาลองใหม่อีกครั้ง',
                'Gagal menamatkan kerja. Sila cuba lagi.',
              ),
      );
      return;
    }
    if (failedCodes.isNotEmpty) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
            content: Text(
              AppStrings.t(
                'Could not end: ${failedCodes.join(', ')}',
                'จบงานไม่สำเร็จ: ${failedCodes.join(', ')}',
                'Gagal tamat: ${failedCodes.join(', ')}',
              ),
            ),
          ),
        );
    }

    var submittedCount = 0;
    for (var i = 0; i < completedSessions.length; i++) {
      final session = completedSessions[i];
      final isDone =
          (session.jobStatusAtCheckout ?? '').trim().toLowerCase() ==
          'completed';
      final proceed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogCtx) => AlertDialog(
          key: const Key('multi-report-intro-dialog'),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.surface),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  AppStrings.t(
                    'REPORT ${i + 1} OF ${completedSessions.length}',
                    'รายงานที่ ${i + 1} จาก ${completedSessions.length}',
                    'LAPORAN ${i + 1} DARIPADA ${completedSessions.length}',
                  ),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neutral,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                AppStrings.t(
                  'Write Report for This Job',
                  'เขียนรายงานสำหรับงานนี้',
                  'Tulis Laporan untuk Kerja Ini',
                ),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.neutral,
                ),
              ),
            ],
          ),
          content: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.jobCode,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neutral,
                  ),
                ),
                if (session.jobTitle.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    session.jobTitle,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.neutral,
                    ),
                  ),
                ],
                if (session.vesselName != null &&
                    session.vesselName!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(
                        Icons.directions_boat_rounded,
                        size: 15,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          session.vesselName!,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isDone
                        ? AppColors.success.withValues(alpha: 0.14)
                        : AppColors.secondary.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    isDone
                        ? AppStrings.t('Completed', 'เสร็จสิ้น', 'Selesai')
                        : AppStrings.t(
                            'In Progress',
                            'กำลังทำ',
                            'Sedang Berjalan',
                          ),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: isDone ? AppColors.success : AppColors.neutral,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const Key('multi-report-later-button'),
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: Text(
                AppStrings.t('Later', 'ไว้ทีหลัง', 'Nanti'),
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            FilledButton(
              key: const Key('multi-report-proceed-button'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.neutral,
                foregroundColor: AppColors.onNeutral,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: Text(
                AppStrings.t(
                  'Open Report (${i + 1}/${completedSessions.length})',
                  'ไปหน้ารายงาน (${i + 1}/${completedSessions.length})',
                  'Buka Laporan (${i + 1}/${completedSessions.length})',
                ),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      );
      if (proceed != true || !mounted) {
        _promptedPendingReportSessionId = session.id;
        break;
      }
      final submitted = await _openTechnicianReport(
        session,
        showCelebration: false,
        reloadAfter: false,
      );
      if (!mounted) return;
      if (submitted) {
        submittedCount++;
      } else {
        _promptedPendingReportSessionId = session.id;
        break;
      }
    }

    if (!mounted) return;
    setState(() => _selectedTechJob = null);
    await _loadInitial();
    if (!mounted) return;
    if (submittedCount == completedSessions.length &&
        completedSessions.isNotEmpty) {
      if (AppPreferencesService.hapticsEnabled) {
        unawaited(HapticFeedback.mediumImpact());
      }
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (_) => JobCompletedDialog(
          jobCode: completedSessions.map((s) => s.jobCode).join(', '),
          isCompleted: completedSessions.every(
            (s) =>
                (s.jobStatusAtCheckout ?? '').trim().toLowerCase() ==
                'completed',
          ),
        ),
      );
    }
  }

  Future<bool> _openTechnicianReport(
    TechnicianWorkSession session, {
    bool showCelebration = true,
    bool reloadAfter = true,
  }) async {
    if (_reportScreenOpen) return false;
    _reportScreenOpen = true;
    bool? submitted;
    try {
      submitted = await Navigator.of(context, rootNavigator: true).push<bool>(
        MaterialPageRoute(
          builder: (_) =>
              TechnicianReportScreen(session: session, mandatory: true),
        ),
      );
    } finally {
      _reportScreenOpen = false;
    }
    if (!mounted) return submitted == true;
    if (submitted == true) {
      if (reloadAfter) {
        setState(() => _selectedTechJob = null);
        await _loadInitial();
        if (!mounted) return true;
      }
      if (showCelebration) {
        final isJobCompleted =
            (session.jobStatusAtCheckout ?? '').trim().toLowerCase() ==
            'completed';
        if (AppPreferencesService.hapticsEnabled) {
          unawaited(HapticFeedback.mediumImpact());
        }
        await showDialog<void>(
          context: context,
          barrierDismissible: true,
          builder: (_) => JobCompletedDialog(
            jobCode: session.jobCode,
            isCompleted: isJobCompleted,
          ),
        );
      }
      return true;
    } else {
      // Keep this session marked as prompted so navigating back from the
      // report screen does not immediately reopen the startup dialog in a loop.
      _promptedPendingReportSessionId = session.id;
      if (reloadAfter) {
        await _loadInitial();
      }
      return false;
    }
  }

  Future<void> _openTechnicianSchedule() async {
    final picked = await Navigator.of(context).push<TechnicianJob>(
      MaterialPageRoute(
        builder: (_) => TechnicianScheduleScreen(
          jobs: _techData?.jobs ?? const <TechnicianJob>[],
          activeJobId: _techData?.activeSession?.jobId,
          alreadyClockedIn:
            _hasScannedAttendanceToday || (_techData?.hasActiveSession ?? false),
        ),
      ),
    );
    if (picked != null && picked.isSelectableForCheckIn && mounted) {
      setState(() {
        _selectedTechJob = picked;
        _actionError = null;
      });
    }
  }

  Future<String?> _currentBreakQuotaUserId() async {
    final user = await AuthService.getSavedUser();
    final id = user?['id']?.toString().trim();
    return (id == null || id.isEmpty) ? null : id;
  }

  Future<void> _syncDailyBreakQuota(TechnicianDashboardData? techData) async {
    if (!_isTechnicianMode) {
      _breakAutoResumeTimer?.cancel();
      if (mounted && _dailyBreakQuota != null) {
        setState(() => _dailyBreakQuota = null);
      }
      return;
    }
    final userId = await _currentBreakQuotaUserId();
    if (!mounted) return;
    if (userId == null) {
      _breakAutoResumeTimer?.cancel();
      setState(() => _dailyBreakQuota = null);
      return;
    }
    if (techData != null) {
      unawaited(
        NotificationHistoryStore.syncFromTechnicianData(
          userId: userId,
          jobs: techData.jobs,
          resolvedJobIds: {
            ...techData.activeJobIds,
            ...techData.todaySessions.map((s) => s.jobId),
          },
          reconcileJobs: true,
        ),
      );
    }
    var quota = await DailyBreakQuotaStore.load(userId: userId);
    final breakSession = techData?.breakSession;
    if (breakSession != null && techData?.activeSession == null) {
      quota = await DailyBreakQuotaStore.markBreakStarted(
        userId: userId,
        sessionId: breakSession.id,
      );
      if (!mounted) return;
      setState(() => _dailyBreakQuota = quota);
      final remaining = quota.remainingSeconds();
      _breakAutoResumeTimer?.cancel();
      if (remaining <= 0) {
        await _autoResumeExpiredBreak(breakSession);
      } else {
        _breakAutoResumeTimer = Timer(
          Duration(seconds: remaining),
          () => _autoResumeExpiredBreak(breakSession),
        );
      }
    } else {
      _breakAutoResumeTimer?.cancel();
      if (quota.activeBreakStartedAt != null) {
        quota = await DailyBreakQuotaStore.markBreakEnded(userId: userId);
      }
      if (!mounted) return;
      setState(() => _dailyBreakQuota = quota);
    }
  }

  Future<void> _autoResumeExpiredBreak(
    TechnicianWorkSession breakSession,
  ) async {
    if (_autoResumingBreak || _actionInProgress || !mounted) return;
    _autoResumingBreak = true;
    try {
      await TechnicianService.resumeBreak(breakSession.id);
      _breakAutoResumeTimer?.cancel();
      final userId = await _currentBreakQuotaUserId();
      if (userId != null) {
        await DailyBreakQuotaStore.markBreakEnded(userId: userId);
        await NotificationHistoryStore.addIfNew(
          userId,
          AppNotificationItem(
            id: 'break-auto:${breakSession.id}:${DateTime.now().toIso8601String().substring(0, 16)}',
            type: 'break',
            title: AppStrings.t(
              'Break limit reached (1h/day)',
              'ครบเวลาพัก 1 ชม./วันแล้ว',
              'Had rehat 1 jam tamat',
            ),
            subtitle: AppStrings.t(
              'Resumed ${breakSession.jobCode} automatically',
              'กลับเข้าทำงาน ${breakSession.jobCode} อัตโนมัติ',
              'Sambung kerja ${breakSession.jobCode} automatik',
            ),
            timestampIso: DateTime.now().toUtc().toIso8601String(),
            jobCode: breakSession.jobCode,
          ),
        );
      }
      if (!mounted) return;
      DynamicIslandToast.show(
        context,
        tone: DynamicIslandTone.warning,
        badge: AppStrings.t(
          'AUTO RESUME',
          'กลับทำงานอัตโนมัติ',
          'SAMBUNG AUTO',
        ),
        title: breakSession.jobCode,
        subtitle: AppStrings.t(
          '1-hour daily break limit reached — resumed work automatically',
          'ครบเวลาพัก 1 ชม./วันแล้ว — กลับเข้าทำงานอัตโนมัติ',
          'Had rehat 1 jam harian tamat — kerja disambung automatik',
        ),
      );
      await _loadInitial();
    } catch (e) {
      if (mounted) {
        setState(() => _actionError = _genericErrorMessage(e));
        if (_techData?.breakSession?.id == breakSession.id) {
          _breakAutoResumeTimer?.cancel();
          _breakAutoResumeTimer = Timer(const Duration(seconds: 20), () {
            if (mounted && _techData?.breakSession?.id == breakSession.id) {
              unawaited(_autoResumeExpiredBreak(breakSession));
            }
          });
        }
      }
    } finally {
      _autoResumingBreak = false;
    }
  }

  Future<void> _technicianBreak() async {
    final active = _techData?.activeSession;
    if (_actionInProgress || active == null) return;
    if (_dailyBreakQuota?.isExhausted() == true) {
      DynamicIslandToast.show(
        context,
        tone: DynamicIslandTone.warning,
        badge: AppStrings.t('BREAK LIMIT', 'ครบเวลาพัก', 'HAD REHAT'),
        title: AppStrings.t(
          'Daily 1-hour break limit reached',
          'ใช้เวลาพักครบ 1 ชม. ของวันนี้แล้ว',
          'Had rehat 1 jam hari ini telah dicapai',
        ),
        subtitle: '',
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        key: const Key('confirm-technician-break-dialog'),
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.surface),
        ),
        title: Text(
          AppStrings.t('Take a Break?', 'ยืนยันพักเบรก?', 'Mula Rehat?'),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.neutral,
          ),
        ),
        content: Text(
          AppStrings.t(
            'Pause work timer for ${active.jobCode}? No photo required.',
            'หยุดจับเวลางาน ${active.jobCode} ชั่วคราว (ไม่ต้องถ่ายรูป)',
            'Hentikan pemasa ${active.jobCode} sementara? Tiada foto diperlukan.',
          ),
          style: TextStyle(
            fontSize: 13.5,
            height: 1.4,
            color: AppColors.textSecondary,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.neutral,
                    side: BorderSide(color: AppColors.cardBorder),
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  onPressed: () => Navigator.of(dialogCtx).pop(false),
                  child: Text(
                    AppStrings.t('Cancel', 'ยกเลิก', 'Batal'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.neutral,
                    foregroundColor: AppColors.onNeutral,
                    minimumSize: const Size(0, 44),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  onPressed: () => Navigator.of(dialogCtx).pop(true),
                  child: Text(
                    AppStrings.t('Take a Break', 'พักเบรก', 'Rehat'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _actionInProgress = true;
      _actionError = null;
      _checkInStageLabel = AppStrings.t(
        'Starting break...',
        'กำลังเริ่มพัก...',
        'Memulakan rehat...',
      );
    });

    try {
      await TechnicianService.startBreak(
        sessionId: active.id,
      );
      final userId = await _currentBreakQuotaUserId();
      if (userId != null) {
        await DailyBreakQuotaStore.markBreakStarted(
          userId: userId,
          sessionId: active.id,
        );
      }

      if (!mounted) return;
      unawaited(WorkTimerNotificationService.cancel());
      DynamicIslandToast.show(
        context,
        tone: DynamicIslandTone.info,
        icon: Icons.free_breakfast_rounded,
        badge: AppStrings.t('ON BREAK', 'พักเบรก', 'REHAT'),
        title: active.jobCode,
        subtitle: AppStrings.t(
          'Break started for ${active.jobCode}',
          'เริ่มพักเบรกงาน ${active.jobCode} แล้ว',
          'Rehat dimulakan untuk ${active.jobCode}',
        ),
      );
      await _loadInitial();
    } catch (e) {
      if (!mounted) return;
      setState(() => _actionError = _genericErrorMessage(e));
    } finally {
      if (mounted) {
        setState(() {
          _actionInProgress = false;
          _checkInStageLabel = null;
        });
      }
    }
  }

  Future<void> _technicianResumeFromBreak(
    TechnicianWorkSession breakSession,
  ) async {
    if (_actionInProgress || _autoResumingBreak) return;
    _breakAutoResumeTimer?.cancel();
    setState(() {
      _actionInProgress = true;
      _actionError = null;
      _checkInStageLabel = AppStrings.t(
        'Resuming work...',
        'กำลังกลับเข้าทำงาน...',
        'Menyambung kerja...',
      );
    });

    try {
      await TechnicianService.resumeBreak(breakSession.id);
      _breakAutoResumeTimer?.cancel();
      final userId = await _currentBreakQuotaUserId();
      if (userId != null) {
        await DailyBreakQuotaStore.markBreakEnded(userId: userId);
      }

      if (!mounted) return;
      DynamicIslandToast.show(
        context,
        tone: DynamicIslandTone.success,
        badge: AppStrings.t('RESUMED', 'กลับทำงาน', 'DISAMBUNG'),
        title: breakSession.jobCode,
        subtitle: AppStrings.t(
          'Resumed work on ${breakSession.jobCode}',
          'กลับเข้าทำงาน ${breakSession.jobCode} เรียบร้อยแล้ว',
          'Kerja disambung pada ${breakSession.jobCode}',
        ),
      );
      await _loadInitial();
    } catch (e) {
      if (!mounted) return;
      setState(() => _actionError = _genericErrorMessage(e));
    } finally {
      if (mounted) {
        setState(() {
          _actionInProgress = false;
          _checkInStageLabel = null;
        });
      }
    }
  }

  Future<void> _technicianEndFromBreak(
    TechnicianWorkSession breakSession,
  ) async {
    if (_actionInProgress || _autoResumingBreak) return;
    _breakAutoResumeTimer?.cancel();
    String selectedJobStatus = 'in_progress';
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.hero),
        ),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.cardBorder,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  AppStrings.t(
                    'End Shift · ${breakSession.jobCode}',
                    'จบงานเลย · ${breakSession.jobCode}',
                    'Tamat Kerja · ${breakSession.jobCode}',
                  ),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neutral,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  AppStrings.t(
                    'Choose job progress before writing your work report.',
                    'เลือกสถานะงานก่อนเข้าไปเขียนรายงานการทำงาน',
                    'Pilih status kerja sebelum menulis laporan.',
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                _buildJobProgressSelector(
                  selectedJobStatus: selectedJobStatus,
                  onSelected: (value) =>
                      setSheetState(() => selectedJobStatus = value),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.neutral,
                    foregroundColor: AppColors.onNeutral,
                    minimumSize: const Size(0, 54),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  icon: const Icon(Icons.edit_note_rounded, size: 21),
                  label: Text(
                    AppStrings.t(
                      'Confirm & Write Report',
                      'ยืนยันจบงานและเขียนรายงาน',
                      'Sahkan & Tulis Laporan',
                    ),
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop(true),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    if (_actionInProgress || _autoResumingBreak) return;
    _breakAutoResumeTimer?.cancel();

    setState(() => _actionInProgress = true);
    try {
      await TechnicianService.endFromBreak(
        sessionId: breakSession.id,
        jobStatus: selectedJobStatus,
      );
      if (!mounted) return;
      unawaited(WorkTimerNotificationService.cancel());
      _breakAutoResumeTimer?.cancel();
      final userId = await _currentBreakQuotaUserId();
      if (userId != null) {
        await DailyBreakQuotaStore.markBreakEnded(userId: userId);
      }
      final completedSession = TechnicianWorkSession(
        id: breakSession.id,
        jobId: breakSession.jobId,
        jobSource: breakSession.jobSource,
        jobCode: breakSession.jobCode,
        jobTitle: breakSession.jobTitle,
        vesselName: breakSession.vesselName,
        status: 'completed',
        checkInAt: breakSession.checkInAt,
        checkOutAt: DateTime.now().toIso8601String(),
        durationMinutes: breakSession.durationMinutes,
        checkInLatitude: breakSession.checkInLatitude,
        checkInLongitude: breakSession.checkInLongitude,
        checkInSelfieStorageKey: breakSession.checkInSelfieStorageKey,
        checkOutSelfieStorageKey: breakSession.checkOutSelfieStorageKey,
        jobStatusAtCheckout: selectedJobStatus,
      );
      setState(() => _actionInProgress = false);
      await _openTechnicianReport(completedSession);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _actionError = _genericErrorMessage(e);
        _actionInProgress = false;
      });
    }
  }

  /// Floating circular check-in centerpiece directly on the clean canvas.
  Widget _mobileActionZone(BuildContext context) {
    if (_isTechnicianMode) {
      final currentWindowCode = _status?['currentWindowCode']?.toString();
      final currentWorkDate = _status?['currentWorkDate']?.toString();
      final windowInfo = currentWindowCode != null
          ? _windowDisplayInfo[currentWindowCode]
          : null;
      final latestCounted =
          _status?['latestCountedEvent'] as Map<String, dynamic>?;
      final windowAlreadyCompleted =
          currentWindowCode != null &&
          (_completedWindowCodes.contains(currentWindowCode) ||
              (latestCounted != null &&
                  latestCounted['workDate']?.toString() == currentWorkDate &&
                  latestCounted['windowCode']?.toString() == currentWindowCode));
      final hasPendingAttendance =
          _pendingLookup != null &&
          _pendingLookup!.state != PendingAttendanceRequestState.absent;
      final pastOfficeCutoff =
          _usesOfficeAttendanceFlow &&
          AttendanceService.isPastOfficeCutoff(
            nowUtc: AttendanceScreen.debugNowProvider().toUtc(),
            windows: _attendanceWindows,
          );
      final canScanAttendanceDirectly =
          windowInfo != null &&
          !windowAlreadyCompleted &&
          !hasPendingAttendance &&
          !pastOfficeCutoff;

      final midDayWindowKey =
          (currentWorkDate != null && currentWindowCode != null)
              ? '$currentWorkDate|$currentWindowCode'
              : null;
      final showScanShortcut =
          !_isTechnicianWorkbench && canScanAttendanceDirectly;
      final techZone = TechnicianJobActionZone(
        data: _techData,
        selectedJob: _selectedTechJob,
        returnedReports: _returnedReports,
        onOpenReturnedReport: _openReturnedReport,
        onViewAllReturnedReports: _openAllReturnedReports,
        dailyBreakQuota: _dailyBreakQuota,
        actionInProgress: _actionInProgress,
        stageLabel: _checkInStageLabel,
        errorMessage: _actionError,
        alreadyClockedIn:
            _hasScannedAttendanceToday || (_techData?.hasActiveSession ?? false),
        openAttendanceWindowLabel: showScanShortcut
            ? AppStrings.scanWindowLabel(windowInfo.label)
            : null,
        openAttendanceWindowKind: showScanShortcut ? windowInfo.kind : null,
        openAttendanceWindowIcon: showScanShortcut ? windowInfo.icon : null,
        openAttendanceWindowCode: showScanShortcut ? currentWindowCode : null,
        midDayAttendanceDismissed:
            midDayWindowKey != null &&
            _dismissedMidDayWindowKey == midDayWindowKey,
        onDismissMidDayAttendance: midDayWindowKey == null
            ? null
            : () => setState(
                () => _dismissedMidDayWindowKey = midDayWindowKey,
              ),
        onRestoreMidDayAttendance: () =>
            setState(() => _dismissedMidDayWindowKey = null),
        onScanAttendance: showScanShortcut
            ? () => _checkIn(windowCode: currentWindowCode!)
            : null,
        onOpenAttendanceTab: widget.onOpenAttendanceTab,
        onRetry: _loadInitial,
        onSelectJob: (job) {
          if (!job.isSelectableForCheckIn) return;
          setState(() {
            _selectedTechJob = job;
            _actionError = null;
          });
        },
        onClearJob: () => setState(() {
          _selectedTechJob = null;
          _actionError = null;
        }),
        onCheckIn: _technicianCheckIn,
        onCheckOut: _technicianCheckOut,
        onCheckOutSession: (s) => _technicianCheckOut(sessionOverride: s),
        onCheckOutAllSessions: _technicianCheckOutAll,
        onStartAdditionalJob: (job) => _technicianCheckIn(jobOverride: job),
        onBreak: _technicianBreak,
        onResumeFromBreak: _technicianResumeFromBreak,
        onEndFromBreak: _technicianEndFromBreak,
        onWriteReport: _openTechnicianReport,
      );
      if (!hasPendingAttendance) return techZone;

      final isMalformed =
          _pendingLookup!.state == PendingAttendanceRequestState.malformed;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            key: const Key('technician-pending-attendance-card'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isMalformed
                  ? AppColors.errorContainer
                  : AppColors.warningContainer,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: isMalformed ? AppColors.error : AppColors.warning,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isMalformed
                      ? AppStrings.t(
                          'Pending attendance data is corrupted',
                          'ข้อมูลสแกนลงเวลาค้างในเครื่องเสียหาย',
                          'Data kehadiran tertunda rosak',
                        )
                      : AppStrings.t(
                          'Pending attendance scan waiting to retry',
                          'มีรายการสแกนลงเวลาค้างรอส่งซ้ำ',
                          'Imbasan kehadiran tertunda menunggu cubaan semula',
                        ),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neutral,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        key: const Key('technician-pending-retry-or-discard'),
                        onPressed: _actionInProgress
                            ? null
                            : (isMalformed
                                  ? _discard
                                  : () => _checkIn(
                                      windowCode: currentWindowCode ?? '',
                                    )),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.neutral,
                          foregroundColor: AppColors.onNeutral,
                        ),
                        child: Text(
                          isMalformed
                              ? AppStrings.t(
                                  'Discard',
                                  'ล้างข้อมูลค้าง',
                                  'Buang',
                                )
                              : AppStrings.t(
                                  'Retry Scan',
                                  'ส่งสแกนซ้ำ',
                                  'Cuba Lagi',
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          techZone,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _actionZone(context),
    );
  }

  TechnicianJob? _currentTechnicianDetailJob() {
    if (!_isTechnicianMode) return null;
    if ((_techData?.allActiveSessions.length ?? 0) >= 2) return null;
    final active = _techData?.activeSession;
    if (active != null && _techData != null) {
      for (final j in _techData!.jobs) {
        if (j.id == active.jobId) return j;
      }
    }
    return _selectedTechJob;
  }

  Widget _mobileActivitySheet(BuildContext context) {
    final detailJob = _currentTechnicianDetailJob();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(color: AppColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.neutral.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_isTechnicianWorkbench) ...[
              if (_status == null)
                StatusBanner(
                  variant: StatusVariant.error,
                  message: _statusError ?? 'Status unavailable.',
                )
              else
                _mobileWindowStepper(context),
            ],
            if (detailJob != null) ...[
              if (!_isTechnicianWorkbench) const Divider(height: AppSpacing.xl),
              TechnicianSelectedJobDetails(
                job: detailJob,
                isActive: _techData?.activeSession != null,
              ),
            ],
            if (_isTechnicianWorkbench) ...[
              if (detailJob != null) const Divider(height: AppSpacing.xl),
              Text(
                AppStrings.t(
                  "TODAY'S WORK SESSIONS",
                  'งานที่ทำวันนี้',
                  'Sesi Kerja Hari Ini',
                ),
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (_techData != null && _techData!.todaySessions.isNotEmpty) ...[
                if ((_techData?.allActiveSessions.length ?? 0) >= 2 &&
                    !_techData!.todaySessions.any((s) => !s.isActive))
                  Text(
                    AppStrings.t(
                      'No completed sessions yet today.',
                      'ยังไม่มีงานที่จบแล้วในวันนี้',
                      'Tiada sesi selesai hari ini.',
                    ),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  )
                else
                  TechnicianTodaySessionsList(
                    sessions: _techData!.todaySessions,
                    hideActive: (_techData?.allActiveSessions.length ?? 0) >= 2,
                  ),
              ] else
                Text(
                  AppStrings.t(
                    'No work sessions recorded yet today.',
                    'ยังไม่มีการลงเวลาใบงานในวันนี้',
                    'Tiada sesi kerja direkod hari ini.',
                  ),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
            ] else ...[
              const Divider(height: AppSpacing.xl),
              _mobileTodaysActivity(context),
            ],
          ],
        ),
      ),
    );
  }

  Widget _mobileWindowStepper(BuildContext context) {
    if (_status == null) return const SizedBox.shrink();
    final current = _windowStepOrder.indexOf(
      _status?['currentWindowCode']?.toString() ?? '',
    );
    final latest = _status?['latestCountedEvent'];
    final recorded = {
      ..._completedWindowCodes,
      if (latest is Map &&
          latest['workDate'] != null &&
          latest['workDate'] == _status?['currentWorkDate'])
        latest['windowCode'],
    };
    final lastRecorded = _windowStepOrder.lastIndexWhere(recorded.contains);
    final position = current >= 0 ? current : lastRecorded;
    final next = position + 1;
    final String guidance;
    if (current >= 0 && !recorded.contains(_windowStepOrder[current])) {
      final label = AppStrings.scanWindowLabel(
        _windowDisplayInfo[_windowStepOrder[current]]!.label,
      );
      guidance = AppStrings.isThai
          ? 'เปิดให้ลงเวลาช่วง$labelแล้ว'
          : '$label window is open';
    } else if (current < 0 && position < _windowStepOrder.length - 1) {
      guidance = AppStrings.t(
        'No active window · Opening time unavailable',
        'ไม่อยู่ในช่วงเวลาสแกน · ยังไม่เปิดช่วงถัดไป',
      );
    } else if (next < _windowStepOrder.length) {
      final nextLabel = AppStrings.scanWindowLabel(
        _windowDisplayInfo[_windowStepOrder[next]]!.label,
      );
      guidance = AppStrings.isThai
          ? 'ช่วงถัดไป: $nextLabel'
          : 'Next: $nextLabel · Opening time unavailable';
    } else {
      guidance = AppStrings.t(
        'No further windows today',
        'ครบทุกช่วงเวลาลงงานของวันนี้แล้ว',
      );
    }
    Color segmentColor(int leftIdx, int rightIdx) {
      if (rightIdx <= position) {
        if (rightIdx == current) return AppColors.secondary;
        if (recorded.contains(_windowStepOrder[leftIdx]) ||
            recorded.contains(_windowStepOrder[rightIdx])) {
          return AppColors.success;
        }
        return AppColors.neutral.withValues(alpha: 0.28);
      }
      return AppColors.cardBorder;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int i = 0; i < _windowStepOrder.length; i++)
              Expanded(
                child: _windowStepItem(
                  index: i,
                  completed: recorded.contains(_windowStepOrder[i]),
                  current: i == current,
                  past: i < position,
                  leftTrackColor: i == 0
                      ? Colors.transparent
                      : segmentColor(i - 1, i),
                  rightTrackColor: i == _windowStepOrder.length - 1
                      ? Colors.transparent
                      : segmentColor(i, i + 1),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(guidance, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  Widget _windowStepItem({
    required int index,
    required bool completed,
    required bool current,
    required bool past,
    required Color leftTrackColor,
    required Color rightTrackColor,
  }) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 320);
    final info = _windowDisplayInfo[_windowStepOrder[index]]!;
    final foreground = completed
        ? AppColors.success
        : current
        ? AppColors.neutral
        : AppColors.textSecondary;
    final state = completed
        ? AppStrings.t('Recorded', 'บันทึกแล้ว')
        : current
        ? AppStrings.t('Open', 'เปิดอยู่')
        : past
        ? AppStrings.t('Passed', 'ผ่านแล้ว')
        : AppStrings.t('Pending', 'รอเวลา');
    final displayLabel = AppStrings.scanWindowLabel(info.label);
    return Semantics(
      label: [displayLabel, state, if (current) 'Current window'].join(', '),
      excludeSemantics: true,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: AnimatedContainer(
                  duration: duration,
                  height: 3,
                  decoration: BoxDecoration(
                    color: leftTrackColor,
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(2),
                    ),
                  ),
                ),
              ),
              AnimatedContainer(
                duration: duration,
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: current
                      ? AppColors.secondary
                      : completed
                      ? AppColors.successContainer
                      : AppColors.surface,
                  border: Border.all(
                    color: current
                        ? AppColors.secondary
                        : completed
                        ? AppColors.success
                        : past
                        ? AppColors.neutral.withValues(alpha: 0.28)
                        : AppColors.cardBorder,
                    width: (current || completed) ? 1.6 : 1.0,
                  ),
                  boxShadow: current
                      ? [
                          BoxShadow(
                            color: AppColors.secondary.withValues(alpha: 0.36),
                            blurRadius: 8,
                            spreadRadius: 1,
                          ),
                        ]
                      : null,
                ),
                child: AnimatedSwitcher(
                  duration: duration,
                  switchInCurve: Curves.easeOutBack,
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: Tween<double>(begin: 0.55, end: 1).animate(animation),
                    child: child,
                  ),
                  child: Icon(
                  completed
                      ? Icons.check_rounded
                      : past
                      ? Icons.remove_rounded
                      : info.icon,
                  key: ValueKey((completed, current, past)),
                  size: 17,
                  color: current ? AppColors.timeActionForeground : foreground,
                  ),
                ),
              ),
              Expanded(
                child: AnimatedContainer(
                  duration: duration,
                  height: 3,
                  decoration: BoxDecoration(
                    color: rightTrackColor,
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(2),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            displayLabel,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            state,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _mobileTodaysActivity(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final status = _status;

    Widget header({Widget? trailing}) => Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        Text(
          AppStrings.t("TODAY'S ACTIVITY", 'กิจกรรมวันนี้'),
          style: textTheme.labelLarge,
        ),
        ?trailing,
      ],
    );

    if (status == null) {
      return header();
    }

    final workDate = status['currentWorkDate']?.toString() ?? '-';
    final rawLatestEvent = status['latestEvent'] as Map<String, dynamic>?;
    final isLatestEventToday =
        rawLatestEvent != null &&
        rawLatestEvent['workDate']?.toString() == workDate;
    final latestEvent = isLatestEventToday ? rawLatestEvent : null;

    if (latestEvent == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header(),
          const SizedBox(height: AppSpacing.sm),
          if (_isTechnicianMode &&
              _techData != null &&
              _techData!.todaySessions.isNotEmpty)
            TechnicianTodaySessionsList(sessions: _techData!.todaySessions)
          else
            Text(
              AppStrings.t(
                'No attendance recorded yet today.',
                'ยังไม่มีการลงเวลาในวันนี้',
              ),
              style: textTheme.bodyMedium,
            ),
        ],
      );
    }

    final counted = latestEvent['counted'];
    final notCountedReason = latestEvent['notCountedReason']?.toString();
    final flag = latestEvent['flag']?.toString();
    final lateMinutes = _positiveMinutes(latestEvent['lateMinutes']);
    final earlyLeaveMinutes = _positiveMinutes(
      latestEvent['earlyLeaveMinutes'],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header(
          trailing: StatusChip(
            label: counted == true
                ? AppStrings.t('Counted', 'นับเวลาแล้ว')
                : AppStrings.t('Not counted', 'ไม่นับเวลา'),
            variant: counted == true
                ? ChipVariant.success
                : ChipVariant.warning,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          AppStrings.t('Latest scan', 'สแกนล่าสุด'),
          style: textTheme.bodySmall,
        ),
        Text(
          _formatScannedAt(latestEvent['scannedAt']?.toString()),
          style: textTheme.titleMedium,
        ),
        if (counted == false && notCountedReason != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: StatusBanner(
              variant: StatusVariant.warning,
              message: _notCountedMessage(notCountedReason),
            ),
          ),
        if (flag != null)
          _MetaLine(
            icon: Icons.flag_outlined,
            text: AppStrings.isThai ? 'สถานะ: $flag' : 'Flag: $flag',
            color: AppColors.textSecondary,
          ),
        if (lateMinutes != null)
          _MetaLine(
            icon: Icons.schedule,
            text: AppStrings.isThai
                ? 'มาสาย: $lateMinutes นาที'
                : 'Late: $lateMinutes minutes',
            color: AppColors.warning,
          ),
        if (earlyLeaveMinutes != null)
          _MetaLine(
            icon: Icons.schedule,
            text: AppStrings.isThai
                ? 'ออกก่อนเวลา: $earlyLeaveMinutes นาที'
                : 'Early Leave: $earlyLeaveMinutes minutes',
            color: AppColors.warning,
          ),
        if (_isTechnicianMode &&
            _techData != null &&
            _techData!.todaySessions.isNotEmpty)
          TechnicianTodaySessionsList(sessions: _techData!.todaySessions),
        if (!_isTechnician &&
            OfficeReportScreen.isEnabled &&
            _completedWindowCodes.contains('leave')) ...[
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            key: const Key('office-report-entry-btn'),
            onPressed: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => OfficeReportScreen(
                    hasLeaveCheckout: _completedWindowCodes.contains('leave'),
                  ),
                ),
              );
            },
            icon: const Icon(Icons.edit_note_rounded),
            label: Text(
              AppStrings.t(
                'Office Daily Report',
                'รายงานประจำวัน (ออฟฟิศ)',
                'Laporan Harian Pejabat',
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _desktopLayout(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final panelDecoration = BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.cardBorder),
          borderRadius: BorderRadius.circular(AppRadius.surface),
          boxShadow: [
            BoxShadow(
              color: AppColors.neutral.withValues(alpha: 0.045),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        );
        final horizontalPadding = constraints.maxWidth >= 1080 ? 32.0 : 20.0;
        final leftColumnWidth = constraints.maxWidth >= 1040 ? 390.0 : 340.0;
        return SingleChildScrollView(
          primary: true,
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            16,
            horizontalPadding,
            32,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1180),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: leftColumnWidth,
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: panelDecoration,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _heroBand(context),
                          Padding(
                            padding: const EdgeInsets.all(AppSpacing.xl),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_isTechnicianMode)
                                  _mobileActionZone(context)
                                else ...[
                                  _statusStrip(context),
                                  const SizedBox(height: AppSpacing.lg),
                                  ..._actionZone(context),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: _isTechnicianWorkbench
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_currentTechnicianDetailJob() != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(AppSpacing.xl),
                                  decoration: panelDecoration,
                                  child: TechnicianSelectedJobDetails(
                                    job: _currentTechnicianDetailJob()!,
                                    isActive: _techData?.activeSession != null,
                                  ),
                                ),
                                const SizedBox(height: 20),
                              ],
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.xl),
                                decoration: panelDecoration,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppStrings.t(
                                        "TODAY'S WORK SESSIONS",
                                        'งานที่ทำวันนี้',
                                        'Sesi Kerja Hari Ini',
                                      ),
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge,
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    if (_techData != null &&
                                        _techData!.todaySessions.isNotEmpty) ...[
                                      if ((_techData?.allActiveSessions.length ??
                                                  0) >=
                                              2 &&
                                          !_techData!.todaySessions
                                              .any((s) => !s.isActive))
                                        Text(
                                          AppStrings.t(
                                            'No completed sessions yet today.',
                                            'ยังไม่มีงานที่จบแล้วในวันนี้',
                                            'Tiada sesi selesai hari ini.',
                                          ),
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color: AppColors.textSecondary,
                                              ),
                                        )
                                      else
                                        TechnicianTodaySessionsList(
                                          sessions: _techData!.todaySessions,
                                          hideActive:
                                              (_techData?.allActiveSessions
                                                      .length ??
                                                  0) >=
                                              2,
                                        ),
                                    ] else
                                      Text(
                                        AppStrings.t(
                                          'No work sessions recorded yet today.',
                                          'ยังไม่มีการลงเวลาใบงานในวันนี้',
                                          'Tiada sesi kerja direkod hari ini.',
                                        ),
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium,
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.xl),
                                decoration: panelDecoration,
                                child: _mobileWindowStepper(context),
                              ),
                              const SizedBox(height: 20),
                              Container(
                                padding: const EdgeInsets.all(AppSpacing.xl),
                                decoration: panelDecoration,
                                child: _todaysActivity(context),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _heroBand(BuildContext context) {
    final workDate = _status?['currentWorkDate']?.toString();
    return AmbientPanel(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _greeting(),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              if (_isTechnician) const TechnicianRoleBadge(),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            _formatDate(workDate),
            style: TextStyle(
              fontSize: 14,
              color: AppColors.onNeutralMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          LiveClock(
            style: Theme.of(context).textTheme.displayMedium!
                .copyWith(color: Colors.white, height: 1.1),
          ),
        ],
      ),
    );
  }

  Widget _statusStrip(BuildContext context) {
    if (_status == null) {
      return StatusBanner(
        variant: StatusVariant.error,
        message: _statusError ?? 'Status unavailable.',
      );
    }

    final status = _status!;
    final windowCode = status['currentWindowCode']?.toString();
    final windowInfo = windowCode == null
        ? null
        : _windowDisplayInfo[windowCode];
    final windowLabel = windowCode == null
        ? AppStrings.t('No active window', 'ไม่อยู่ในช่วงเวลาสแกน')
        : (windowInfo != null
              ? AppStrings.scanWindowLabel(windowInfo.label)
              : 'Unrecognized window ($windowCode)');

    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        StatusChip(
          label: windowLabel,
          variant: windowInfo != null
              ? ChipVariant.active
              : (windowCode == null ? ChipVariant.info : ChipVariant.warning),
          icon: Icons.schedule,
        ),
      ],
    );
  }

  List<Widget> _actionZone(BuildContext context) {
    final widgets = <Widget>[];

    if (_actionError != null) {
      widgets.add(
        StatusBanner(variant: StatusVariant.error, message: _actionError!),
      );
      widgets.add(const SizedBox(height: AppSpacing.lg));
    }

    // claude_prompt.txt (v171 §5 "allow safe retry without duplicate
    // upload"): the Web-only in-memory fallback's own equivalent of this
    // banner -- on every other platform, the SAME condition is already
    // covered by `_pendingLookup`'s own `valid` state below (a durably
    // persisted record with a photo but no storageKey yet also renders
    // the "Retry" banner/button), so no separate banner is needed there.
    if (kIsWeb && _webInMemoryPhoto != null && !_actionInProgress) {
      widgets.addAll([
        const StatusBanner(
          variant: StatusVariant.warning,
          message:
              'A captured attendance photo could not be uploaded. Tap '
              'Retry to upload it without retaking the photo.',
        ),
        const SizedBox(height: AppSpacing.lg),
      ]);
    }

    // claude_prompt.txt (v161 §7 "show upload progress / submission
    // progress separately where practical"): names the specific
    // in-progress step without altering the Check-In button's own label
    // or design.
    if (_checkInStageLabel != null &&
        _pendingLookup?.state != PendingAttendanceRequestState.absent) {
      widgets.addAll([
        Text(
          _checkInStageLabel!,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: AppSpacing.sm),
      ]);
    }

    final lookup = _pendingLookup;
    if (lookup == null) {
      widgets.addAll([
        StatusBanner(
          variant: StatusVariant.error,
          message:
              _pendingError ?? 'Unable to determine pending request state.',
        ),
        const SizedBox(height: AppSpacing.md),
        PrimaryActionButton(label: 'Try again', onPressed: _loadPendingOnly),
      ]);
      return widgets;
    }

    if (lookup.conflictingLegacyRecord != null) {
      widgets.addAll([
        const StatusBanner(
          variant: StatusVariant.warning,
          message:
              'A conflicting earlier attendance request was found for '
              'your account. Please contact your administrator for '
              'assistance.',
        ),
        const SizedBox(height: AppSpacing.lg),
      ]);
    }

    widgets.addAll(_buildPrimaryAction(lookup.state));
    return widgets;
  }

  List<Widget> _buildCheckInAction() {
    if (!_isTechnician &&
        AttendanceService.isPastOfficeCutoff(
          nowUtc: AttendanceScreen.debugNowProvider().toUtc(),
          windows: _attendanceWindows,
        )) {
      return [
        TimeActionButton(
          label: AppStrings.t('Check In', 'ลงเวลาเข้า', 'Daftar Masuk'),
          icon: Icons.nights_stay_outlined,
          enabled: false,
          onPressed: null,
          hint: AppStrings.t(
            'Office attendance is closed for today',
            'ระบบลงเวลาฝั่งออฟฟิศปิดรับแล้ววันนี้',
            'Kehadiran pejabat ditutup untuk hari ini',
          ),
        ),
      ];
    }

    final status = _status;
    final currentWorkDate = status?['currentWorkDate']?.toString();
    final currentWindowCode = status?['currentWindowCode']?.toString();

    if (currentWindowCode == null) {
      return [
        TimeActionButton(
          label: AppStrings.t('Check In', 'ลงเวลาเข้า'),
          icon: Icons.schedule,
          enabled: false,
          onPressed: null,
          hint: AppStrings.t(
            'Opens in a scheduled window',
            'เปิดให้กดในช่วงเวลาที่กำหนด',
          ),
        ),
      ];
    }

    final windowInfo = _windowDisplayInfo[currentWindowCode];
    if (windowInfo == null) {
      return [
        TimeActionButton(
          label: AppStrings.t('Check In', 'ลงเวลาเข้า'),
          icon: Icons.schedule,
          enabled: false,
          onPressed: null,
          hint: AppStrings.t(
            'Opens in a scheduled window',
            'เปิดให้กดในช่วงเวลาที่กำหนด',
          ),
        ),
      ];
    }

    final latestCountedEvent =
        status?['latestCountedEvent'] as Map<String, dynamic>?;
    final alreadyCompleted =
        latestCountedEvent != null &&
        latestCountedEvent['workDate']?.toString() == currentWorkDate &&
        latestCountedEvent['windowCode']?.toString() == currentWindowCode;

    final actionLabel = windowInfo.kind == 'in'
        ? AppStrings.t('Check In', 'ลงเวลาเข้า')
        : AppStrings.t('Check Out', 'ลงเวลาออก');
    final displayWindowLabel = AppStrings.scanWindowLabel(windowInfo.label);

    if (alreadyCompleted) {
      final isCheckoutWindow =
          currentWindowCode == 'lunch_out' || currentWindowCode == 'leave';
      final completedLabel = isCheckoutWindow
          ? AppStrings.t('Checked Out', 'เช็คเอาท์แล้ว', 'Sudah Keluar')
          : AppStrings.t('Checked In', 'เช็คอินแล้ว', 'Sudah Masuk');
      return [
        TimeActionButton(
          label: completedLabel,
          icon: Icons.check_circle_outline,
          enabled: false,
          completed: true,
          onPressed: null,
          hint: AppStrings.isThai
              ? '$displayWindowLabel • บันทึกแล้ว'
              : '${windowInfo.label} • Already recorded',
        ),
      ];
    }

    return [
      TimeActionButton(
        label: actionLabel,
        icon: windowInfo.icon,
        hint: _actionInProgress
            ? (_checkInStageLabel ?? displayWindowLabel)
            : displayWindowLabel,
        loading: _actionInProgress,
        onPressed: () => _checkIn(windowCode: currentWindowCode),
      ),
    ];
  }

  List<Widget> _buildPrimaryAction(PendingAttendanceRequestState state) {
    switch (state) {
      case PendingAttendanceRequestState.absent:
        return _buildCheckInAction();
      case PendingAttendanceRequestState.valid:
        // claude_prompt.txt (v171 §3 "including the selected attendance
        // action/window"): the pending record's own stored `windowCode`
        // (set once, at the start of the attempt -- never the CURRENT
        // window, which may have since advanced) is surfaced here purely
        // as informational text; it does not change which window is
        // blocked or how the retry itself behaves.
        final pendingWindowCode = _pendingLookup?.record?['windowCode'];
        final pendingWindowLabel = pendingWindowCode is String
            ? _windowDisplayInfo[pendingWindowCode]?.label
            : null;
        return [
          StatusBanner(
            variant: StatusVariant.warning,
            message: pendingWindowLabel != null
                ? 'A check-in for $pendingWindowLabel is waiting to be sent.'
                : 'A check-in is waiting to be sent.',
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryCtaButton(
            label: AppStrings.t('Retry', 'ลองอีกครั้ง'),
            loading: _actionInProgress,
            onPressed: () => _checkIn(
              windowCode: _status?['currentWindowCode']?.toString() ?? '',
            ),
          ),
        ];
      case PendingAttendanceRequestState.malformed:
        return [
          StatusBanner(
            variant: StatusVariant.error,
            message: AppStrings.t(
              'A stored check-in could not be read and cannot be retried.',
              'ไม่สามารถอ่านรายการลงเวลาที่ค้างอยู่ได้',
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryActionButton(
            label: AppStrings.t('Discard', 'ลบทิ้ง'),
            loading: _actionInProgress,
            onPressed: _discard,
          ),
        ];
    }
  }

  Widget _todaysActivity(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final status = _status;

    Widget sectionLabel() =>
        Text("TODAY'S ACTIVITY", style: textTheme.labelSmall);

    if (status == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          sectionLabel(),
          const SizedBox(height: AppSpacing.sm),
        ],
      );
    }

    final workDate = status['currentWorkDate']?.toString() ?? '-';
    final rawLatestEvent = status['latestEvent'] as Map<String, dynamic>?;
    final isLatestEventToday =
        rawLatestEvent != null &&
        rawLatestEvent['workDate']?.toString() == workDate;
    final latestEvent = isLatestEventToday ? rawLatestEvent : null;

    if (latestEvent == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          sectionLabel(),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'No attendance recorded yet today.',
            style: textTheme.bodyMedium,
          ),
        ],
      );
    }

    final counted = latestEvent['counted'];
    final notCountedReason = latestEvent['notCountedReason']?.toString();
    final flag = latestEvent['flag']?.toString();
    final lateMinutes = _positiveMinutes(latestEvent['lateMinutes']);
    final earlyLeaveMinutes = _positiveMinutes(
      latestEvent['earlyLeaveMinutes'],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sectionLabel(),
        const Divider(height: AppSpacing.lg),
        DetailRow(
          icon: Icons.login,
          label: 'Last check-in',
          value: latestEvent['scannedAt']?.toString() ?? '-',
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: StatusChip(
            label: counted == true ? 'Counted' : 'Not counted',
            variant: counted == true
                ? ChipVariant.success
                : ChipVariant.warning,
          ),
        ),
        if (counted == false && notCountedReason != null)
          _MetaLine(
            icon: Icons.info_outline,
            text: _notCountedMessage(notCountedReason),
            color: AppColors.warning,
          ),
        if (flag != null)
          _MetaLine(
            icon: Icons.flag_outlined,
            text: 'Flag: $flag',
            color: AppColors.textSecondary,
          ),
        if (lateMinutes != null)
          _MetaLine(
            icon: Icons.schedule,
            text: 'Late: $lateMinutes minutes',
            color: AppColors.warning,
          ),
        if (earlyLeaveMinutes != null)
          _MetaLine(
            icon: Icons.schedule,
            text: 'Early Leave: $earlyLeaveMinutes minutes',
            color: AppColors.warning,
          ),
      ],
    );
  }
}

class _MetaLine extends StatelessWidget {
  const _MetaLine({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontSize: 13),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ),
        ],
      ),
    );
  }
}
