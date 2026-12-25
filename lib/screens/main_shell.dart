import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';


import '../l10n/app_strings.dart';
import '../services/app_preferences_service.dart';
import '../services/app_update_service.dart';
import '../services/attendance_service.dart';
import '../services/language_service.dart';
import '../services/auth_service.dart';
import '../services/network_status_service.dart';
import '../services/new_job_tracker.dart';
import '../services/notification_history_store.dart';
import '../services/technician_service.dart';
import '../services/theme_service.dart';
import '../services/work_timer_notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_quick_drawer.dart';
import '../widgets/app_side_nav.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/new_job_popup_dialog.dart';
import '../widgets/pay_wallet_card.dart';


import 'attendance_screen.dart';
import 'device_check_screen.dart';
import 'history_screen.dart';
import 'profile_screen.dart';
import 'technician_history_screen.dart';
import 'work_trial_screen.dart';

// claude_prompt.txt (v123 -- Implement Bottom Navigation Shell): the new
// top-level destination SplashScreen/LoginScreen now navigate to instead
// of AttendanceScreen directly (see those two files' own updated comments).
// This widget owns ONLY tab selection -- no Attendance/History/Profile
// business logic lives here (task §5 "keep navigation logic separate from
// individual screen business logic" / "do not duplicate Attendance logic
// in the navigation shell").
//
// `IndexedStack` (not a per-tap `Navigator`) is deliberate: tab State stays
// alive while navigation only changes visibility. Theme listeners rebuild
// each screen widget with a stable key so its colors refresh without
// disposing the screen State or repeating initState-driven requests.
//
// AttendanceScreen and ProfileScreen are each still their own complete,
// unmodified `Scaffold` (AttendanceScreen keeps its existing AppBar with
// Refresh/Profile/Sign-out actions; ProfileScreen keeps its own AppBar).
// Nesting a Scaffold inside this shell's body is intentional, not an
// oversight -- it is the smallest-risk way to satisfy "preserve the
// current Attendance UI" and "do not modify attendance-related services
// unless strictly necessary for integration" while still adding a
// persistent bottom nav bar beneath it. This does mean Profile is now
// reachable two ways (the bottom tab, and AttendanceScreen's own AppBar
// icon, which still pushes a second, separate ProfileScreen instance on
// top of the stack) -- flagged in this round's PROGRESS_LOG.md report as a
// known redundancy, intentionally left alone rather than trimming
// AttendanceScreen's AppBar, which this task did not ask for.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _index = 0;

  /// Lazily hydrate non-initial tabs on first visit so Splash -> Attendance
  /// only builds and fetches AttendanceScreen (eliminating the 4-tab startup
  /// build & network spike), while preserving state once visited.
  final Set<int> _visitedTabs = {0};
  final ValueNotifier<bool> _attendanceTabActive = ValueNotifier<bool>(true);
  final ValueNotifier<bool> _technicianTabActive = ValueNotifier<bool>(false);
  final ValueNotifier<int> _attendanceRefreshTick = ValueNotifier<int>(0);
  final ValueNotifier<TechnicianJob?> _pendingSelectJobNotifier =
      ValueNotifier<TechnicianJob?>(null);
  bool _isTechnician = false;
  bool _appliedInitialTab = false;
  bool _attendanceWindowDue = false;
  bool _technicianActionDue = false;
  bool _attendanceBadgeChecking = false;
  DateTime? _lastAttendanceBadgeCheck;
  bool _newJobPolling = false;
  bool _newJobPopupOpen = false;
  bool _availableJobsPending = true;
  bool _availableJobsChecking = false;
  bool _wasBackgrounded = false;
  Timer? _revisionTimer;
  bool _revisionPolling = false;
  bool _revisionDialogOpen = false;
  bool _appResumed = true;
  final Set<String> _seenRevisions = {};
  final Set<String> _notifiedRevisions = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_syncRoleTabs());
    _revisionTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) {
        _checkReturnedReports();
        _checkNewJobsInBackgroundTab();
        _checkAvailableJobs();
        _checkAttendanceBadge();
      },
    );
    AttendanceService.attendanceUpdatedNotifier.addListener(
      _onAttendanceUpdatedSignal,
    );
    TechnicianService.returnedReportCount.addListener(
      _onReturnedReportCountChanged,
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) {
        _refreshNotificationBadge();
        unawaited(_checkAvailableJobs());
        unawaited(AppUpdateService.checkForUpdate(force: true).then((info) async {
          if (!mounted || info == null) return;
          await AppUpdateDialog.show(context, info);
        }));
      },
    );
  }

  Future<void> _syncRoleTabs() async {
    try {
      final isTech = await AuthService.isTechnician();
      if (!mounted) return;
      final shouldStartOnTechnician =
          !_appliedInitialTab && isTech && _index == 0;
      _appliedInitialTab = true;
      if (isTech != _isTechnician || shouldStartOnTechnician) {
        setState(() {
          _isTechnician = isTech;
          if (isTech) {
            _visitedTabs.add(1);
            if (shouldStartOnTechnician) {
              _index = 1;
              _attendanceTabActive.value = false;
              _technicianTabActive.value = true;
            }
          } else if (_index >= 4) {
            _index = 3;
          }
          for (var i = 0; i < _cachedTabs.length; i++) {
            _cachedTabs[i] = null;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _refreshNotificationBadge() async {
    try {
      final user = await AuthService.getSavedUser();
      final userId = user?['id']?.toString().trim() ?? '';
      if (userId.isNotEmpty) {
        await NotificationHistoryStore.refreshUnreadCount(userId);
      }
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _wasBackgrounded = true;
    }
    if (_appResumed) {
      if (_wasBackgrounded) {
        _wasBackgrounded = false;
        _availableJobsPending = true;
        unawaited(_checkAttendanceBadge(force: true));
        unawaited(
          AppUpdateService.checkForUpdate(force: true).then((info) async {
            if (!mounted || info == null) return;
            await AppUpdateDialog.show(context, info);
          }),
        );
      }
      unawaited(_checkAvailableJobs());
    }
  }

  void _onAttendanceUpdatedSignal() {
    unawaited(_checkAttendanceBadge(force: true));
  }

  void _onReturnedReportCountChanged() {
    _syncTechnicianActionDue();
  }

  bool _lastTechnicianHasWork = false;
  bool _technicianWorking = false;

  void _setTechnicianWorking(bool working) {
    if (!mounted || _technicianWorking == working) return;
    setState(() => _technicianWorking = working);
  }

  void _syncTechnicianActionDue() {
    final due =
        _lastTechnicianHasWork || TechnicianService.returnedReportCount.value > 0;
    if (!mounted || _technicianActionDue == due) return;
    setState(() => _technicianActionDue = due);
  }

  void _setAttendanceWindowDue(bool due) {
    if (!mounted || _attendanceWindowDue == due) return;
    setState(() => _attendanceWindowDue = due);
  }

  Future<void> _checkAttendanceBadge({bool force = false}) async {
    if (!mounted ||
        !_appResumed ||
        _attendanceBadgeChecking ||
        TechnicianService.isUsingMockOverride) {
      return;
    }
    final now = DateTime.now();
    if (!force &&
        _lastAttendanceBadgeCheck != null &&
        now.difference(_lastAttendanceBadgeCheck!) <
            const Duration(seconds: 60)) {
      return;
    }
    _attendanceBadgeChecking = true;
    _lastAttendanceBadgeCheck = now;
    try {
      final status = await AttendanceService.getAttendanceStatus();
      final code = status['currentWindowCode']?.toString().trim();
      final workDate = status['currentWorkDate']?.toString();
      final completed = <String>{};
      if (code != null &&
          code.isNotEmpty &&
          workDate != null &&
          workDate.isNotEmpty) {
        try {
          final date = DateTime.parse(workDate);
          final scans = await AttendanceService.getMyScans(
            from: date,
            to: date,
          );
          for (final scan in scans) {
            final wc = scan['windowCode']?.toString();
            if (wc != null && wc.isNotEmpty) completed.add(wc);
          }
        } catch (_) {}
      }
      _setAttendanceWindowDue(AttendanceScreen.isWindowDue(status, completed));
    } catch (_) {
      // Keep last known badge state on transient errors.
    } finally {
      _attendanceBadgeChecking = false;
    }
  }

  Future<void> _checkAvailableJobs() async {
    if (!mounted || !_appResumed || !_availableJobsPending ||
        _availableJobsChecking || _newJobPopupOpen || _revisionDialogOpen ||
        _exitDialogOpen || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _availableJobsChecking = true;
    try {
      final roles = await AuthService.getSavedRoles();
      if (!AuthService.hasTechnicianRole(roles)) {
        _availableJobsPending = false;
        return;
      }
      final dashboard = await TechnicianService.getMyJobs();
      if (!mounted || !_appResumed) return;
      final user = await AuthService.getSavedUser();
      final userId = user?['id']?.toString().trim() ?? '';
      final activeIds = dashboard.activeJobIds;
      final breakJobId = dashboard.breakSession?.jobId;
      final candidateJobs = dashboard.jobs
          .where(
            (job) =>
                job.isSelectableForCheckIn &&
                !activeIds.contains(job.id) &&
                job.id != breakJobId,
          )
          .toList();
      if (userId.isNotEmpty) {
        await NewJobTracker.pruneDismissedReviewIds(
          userId,
          candidateJobs.map((j) => j.id).toSet(),
        );
      }
      _lastTechnicianHasWork = AttendanceScreen.isTechnicianActionDue(dashboard);
      _setTechnicianWorking(dashboard.hasActiveSession);
      _syncTechnicianActionDue();
      if (dashboard.hasPendingReport) {
        return;
      }
      // Do not interrupt a technician who is already active on site with the
      // "jobs to review" popup — the "+N" Start Another Job button and tab dot
      // already indicate waiting jobs.
      if (dashboard.hasActiveSession) {
        _availableJobsPending = false;
        return;
      }
      final dismissedIds = userId.isEmpty
          ? const <String>{}
          : await NewJobTracker.loadDismissedReviewIds(userId);
      final jobs = candidateJobs
          .where((job) => !dismissedIds.contains(job.id))
          .toList();
      if (jobs.isEmpty) {
        _availableJobsPending = false;
        return;
      }
      if (_newJobPopupOpen || _revisionDialogOpen || _exitDialogOpen ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      _availableJobsPending = false;
      _newJobPopupOpen = true;
      try {
        final result = await showNewJobPopupDialogWithAction(
          context,
          jobs: jobs,
          hasScannedAttendanceToday: true,
          existingJobs: true,
        );
        if (userId.isNotEmpty &&
            (result.action == NewJobPopupAction.viewJob ||
                result.action == NewJobPopupAction.acknowledge)) {
          await NewJobTracker.markReviewDismissed(
            userId,
            jobs.map((j) => j.id),
          );
        }
        if (result.action == NewJobPopupAction.viewJob &&
            result.job != null &&
            mounted) {
          _selectTab(_isTechnician ? 1 : 0);
          _pendingSelectJobNotifier.value = result.job;
        }
      } finally {
        _newJobPopupOpen = false;
      }
    } catch (_) {
      // Retry on the next foreground poll when the network is available.
    } finally {
      _availableJobsChecking = false;
      if (mounted && _appResumed && !_availableJobsPending) {
        unawaited(_checkReturnedReports());
      }
    }
  }

  Future<void> _checkNewJobsInBackgroundTab() async {
    if (!mounted ||
        !_appResumed ||
        (_isTechnician
            ? _technicianTabActive.value
            : _attendanceTabActive.value) ||
        _newJobPolling || _availableJobsChecking ||
        _newJobPopupOpen ||
        _revisionDialogOpen ||
        _exitDialogOpen ||
        TechnicianService.isUsingMockOverride ||
        !AppPreferencesService.jobAlertsEnabled) {
      return;
    }
    _newJobPolling = true;
    try {
      final roles = await AuthService.getSavedRoles();
      if (!AuthService.hasTechnicianRole(roles)) return;
      final user = await AuthService.getSavedUser();
      final userId = user?['id']?.toString().trim() ?? '';
      if (userId.isEmpty) return;

      final fresh = await TechnicianService.getMyJobs();
      if (!mounted) return;
      unawaited(
        WorkTimerNotificationService.syncNewJobBackgroundMonitor(
          enabled: AppPreferencesService.jobAlertsEnabled,
          knownJobIds: NewJobTracker.selectableJobIds(fresh.jobs).toList(),
        ),
      );
      final detected = await NewJobTracker.detectAndRecord(
        userId: userId,
        jobs: fresh.jobs,
      );
      final newJobs = detected
          .where((j) => !fresh.activeJobIds.contains(j.id))
          .toList(growable: false);
      if (newJobs.isEmpty ||
          !mounted ||
          !_appResumed ||
          _exitDialogOpen ||
          _revisionDialogOpen ||
          _newJobPopupOpen) {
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
      ];
      unawaited(
        WorkTimerNotificationService.showNewJobAlert(
          title: alertTitle,
          body: alertParts.isEmpty ? primary.jobCode : alertParts.join(' · '),
          vibrate: AppPreferencesService.hapticsEnabled,
        ),
      );

      if (ModalRoute.of(context)?.isCurrent != true) return;
      _newJobPopupOpen = true;
      NewJobPopupResult result;
      try {
        result = await showNewJobPopupDialogWithAction(
          context,
          jobs: newJobs,
          hasScannedAttendanceToday: true,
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
      if (result.action == NewJobPopupAction.viewJob &&
          result.job != null &&
          mounted) {
        _selectTab(_isTechnician ? 1 : 0);
        _pendingSelectJobNotifier.value = result.job;
      }
    } catch (_) {
      // Silent background poll — ignore transient network blips.
    } finally {
      _newJobPolling = false;
    }
  }

  Future<void> _checkReturnedReports() async {
    if (!mounted || !_appResumed || _revisionPolling || _revisionDialogOpen ||
        _availableJobsChecking || _newJobPopupOpen) {
      return;
    }
    _revisionPolling = true;
    try {
      final roles = await AuthService.getSavedRoles();
      if (!AuthService.hasTechnicianRole(roles)) return;
      final user = await AuthService.getSavedUser();
      final userId = user?['id']?.toString() ?? '';
      if (userId.isEmpty) return;
      final reports = await TechnicianService.getReturnedReports();
      final markers = reports
          .map((r) => '${r['id']}:${r['updatedAt'] ?? r['updated_at'] ?? ''}')
          .where((m) => m != ':')
          .toList(growable: false);
      unawaited(WorkTimerNotificationService.syncReturnedReportMarkers(markers));
      unawaited(
        NotificationHistoryStore.syncFromTechnicianData(
          userId: userId,
          jobs: const [],
          returnedReports: reports,
          reconcileRevisions: true,
        ),
      );
      for (final report in reports) {
        final id = report['id']?.toString() ?? '';
        final stamp =
            (report['updatedAt'] ?? report['updated_at'])?.toString() ?? '';
        final marker = '$id:$stamp';
        if (_seenRevisions.contains('$userId:$marker')) continue;
        final feedbackLine = (report['workDescription']?.toString() ?? '')
            .split('\n')
            .where((line) => line.contains(TechnicianService.revisionFeedbackMarker))
            .lastOrNull;
        final reason = feedbackLine?.split(TechnicianService.revisionFeedbackMarker).last.trim() ?? '';
        final jobCode = (report['jobCode'] ?? report['displayJobCode'])?.toString().trim() ?? '';
        if (_notifiedRevisions.add('$userId:$marker')) {
          unawaited(
            WorkTimerNotificationService.showReturnedReportAlert(
              title: jobCode.isNotEmpty
                  ? AppStrings.t(
                      'Report returned: $jobCode',
                      'รายงานถูกตีกลับ: $jobCode',
                      'Laporan dipulangkan: $jobCode',
                    )
                  : AppStrings.t(
                      'Report returned',
                      'รายงานของคุณถูกตีกลับ',
                      'Laporan anda dikembalikan',
                    ),
              body: reason.isNotEmpty
                  ? reason
                  : AppStrings.t(
                      'Reviewer requested edits. Tap to revise and resubmit.',
                      'ผู้ตรวจขอให้แก้ไขรายงาน แตะเพื่อเปิดแก้ไขและส่งอีกครั้ง',
                      'Sila semak maklum balas dan kemas kini laporan.',
                    ),
              vibrate: AppPreferencesService.hapticsEnabled,
            ),
          );
        }
        if (!mounted || !_appResumed || _exitDialogOpen ||
            _availableJobsChecking || _newJobPopupOpen ||
            ModalRoute.of(context)?.isCurrent != true) {
          return;
        }
        _revisionDialogOpen = true;
        final open = await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            scrollable: true,
            icon: Icon(Icons.assignment_return_outlined, color: AppColors.warning),
            title: Text(
              AppStrings.t(
                'Report returned',
                'รายงานของคุณถูกตีกลับ',
                'Laporan anda dikembalikan',
              ),
            ),
            content: Text(
              reason.isNotEmpty ? reason : AppStrings.t(
                'Please review the feedback and update your report.',
                'ผู้ตรวจขอให้แก้ไขรายงาน กรุณาตรวจสอบข้อความและส่งอีกครั้ง',
                'Sila semak maklum balas dan kemas kini laporan.',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(AppStrings.t('Later', 'ไว้ภายหลัง', 'Kemudian')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(
                  AppStrings.t('View report', 'ดูรายงาน', 'Lihat laporan'),
                ),
              ),
            ],
          ),
        );
        _revisionDialogOpen = false;
        if (!mounted) return;
        _seenRevisions.add('$userId:$marker');
        if (open == true) {
          await Navigator.of(context).push(
            MaterialPageRoute<bool>(
              builder: (_) => TechnicianHistoryScreen(revisionReportId: id),
            ),
          );
        }
        break;
      }
    } catch (_) {
      // Retry on the next foreground poll.
    } finally {
      _revisionPolling = false;
    }
  }

  static final Listenable _shellListenable = Listenable.merge([
    ThemeService.themeModeNotifier,
    LanguageService.languageNotifier,
  ]);

  // Each tab listens for theme and language changes independently. Rebuilding
  // the screen widget with the same key refreshes colors and copy while
  // retaining its State.
  int get _tabCount => _isTechnician ? 5 : 4;
  int get _profileTabIndex => _isTechnician ? 4 : 3;

  Widget _buildTab(int index) {
    if (_isTechnician) {
      switch (index) {
        case 0:
          return ListenableBuilder(
            listenable: _shellListenable,
            builder: (_, _) => AttendanceScreen(
              key: const ValueKey('attendance-tab'),
              mode: AttendanceScreenMode.attendanceOnly,
              isTabActiveListenable: _attendanceTabActive,
              refreshSignalListenable: _attendanceRefreshTick,
              onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
              onOpenProfile: () => _selectTab(_profileTabIndex),
              onAttendanceChanged: () => _attendanceRefreshTick.value++,
              onAttendanceDueChanged: _setAttendanceWindowDue,
            ),
          );
        case 1:
          return ListenableBuilder(
            listenable: _shellListenable,
            builder: (_, _) => AttendanceScreen(
              key: const ValueKey('technician-tab'),
              mode: AttendanceScreenMode.technicianWorkbench,
              isTabActiveListenable: _technicianTabActive,
              pendingSelectJobNotifier: _pendingSelectJobNotifier,
              refreshSignalListenable: _attendanceRefreshTick,
              onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
              onOpenProfile: () => _selectTab(_profileTabIndex),
              onOpenAttendanceTab: () => _selectTab(0),
              onTechnicianDueChanged: (hasWork) {
                _lastTechnicianHasWork = hasWork;
                _syncTechnicianActionDue();
              },
              onTechnicianWorkingChanged: _setTechnicianWorking,
            ),
          );
        case 2:
          return ListenableBuilder(
            listenable: _shellListenable,
            builder: (_, _) => HistoryScreen(
              key: const ValueKey('history-tab'),
              onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
            ),
          );
        case 3:
          return ListenableBuilder(
            listenable: _shellListenable,
            builder: (_, _) => WorkTrialScreen(
              key: const ValueKey('pay-leave-tab'),
              onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
            ),
          );
        case 4:
        default:
          return ListenableBuilder(
            listenable: _shellListenable,
            builder: (_, _) => ProfileScreen(
              key: const ValueKey('profile-tab'),
              onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
            ),
          );
      }
    }
    switch (index) {
      case 0:
        return ListenableBuilder(
          listenable: _shellListenable,
          builder: (_, _) => AttendanceScreen(
            key: const ValueKey('attendance-tab'),
            mode: AttendanceScreenMode.attendanceOnly,
            isTabActiveListenable: _attendanceTabActive,
            pendingSelectJobNotifier: _pendingSelectJobNotifier,
            refreshSignalListenable: _attendanceRefreshTick,
            onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
            onOpenProfile: () => _selectTab(_profileTabIndex),
            onAttendanceChanged: () => _attendanceRefreshTick.value++,
            onAttendanceDueChanged: _setAttendanceWindowDue,
          ),
        );
      case 1:
        return ListenableBuilder(
          listenable: _shellListenable,
          builder: (_, _) => HistoryScreen(
            key: const ValueKey('history-tab'),
            onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
          ),
        );
      case 2:
        return ListenableBuilder(
          listenable: _shellListenable,
          builder: (_, _) => WorkTrialScreen(
            key: const ValueKey('pay-leave-tab'),
            onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
          ),
        );
      case 3:
      default:
        return ListenableBuilder(
          listenable: _shellListenable,
          builder: (_, _) => ProfileScreen(
            key: const ValueKey('profile-tab'),
            onOpenDrawer: () => _scaffoldKey.currentState?.openDrawer(),
          ),
        );
    }
  }

  final List<Widget?> _cachedTabs = List<Widget?>.filled(5, null);
  final _scrollControllers = List.generate(5, (_) => ScrollController());
  bool _exitDialogOpen = false;

  Future<void> _confirmExit() async {
    if (_exitDialogOpen || ModalRoute.of(context)?.isCurrent != true) return;
    _exitDialogOpen = true;
    var closing = false;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, update) {
            final reduceMotion = MediaQuery.disableAnimationsOf(context);
            Future<void> exit() async {
              if (closing) return;
              update(() => closing = true);
              if (!reduceMotion) {
                await Future<void>.delayed(const Duration(milliseconds: 900));
              }
              if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) return;
              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
                await const MethodChannel('com.cirrusgroup.ems/app_lifecycle')
                    .invokeMethod<void>('exitApp');
              } else {
                await SystemNavigator.pop();
              }
              if (context.mounted && ModalRoute.of(context)?.isCurrent == true) {
                Navigator.pop(context);
              }
            }

            return PopScope(
              canPop: !closing,
              child: AlertDialog(
                scrollable: true,
                icon: Center(
                  child: SizedBox.square(
                    dimension: 68,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (closing && !reduceMotion)
                          Positioned.fill(
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              strokeCap: StrokeCap.round,
                              color: AppColors.secondary,
                              backgroundColor: AppColors.cardBorder,
                            ),
                          ),
                        const AppLogo(size: 44),
                      ],
                    ),
                  ),
                ),
                title: Semantics(
                  liveRegion: closing,
                  child: Text(closing
                      ? AppStrings.t('Closing Cirrus EMS…', 'กำลังปิดแอป…', 'Menutup Cirrus EMS…')
                      : AppStrings.t('Exit Cirrus EMS?', 'ท่านจะออกจากแอปใช่ไหม?', 'Keluar daripada Cirrus EMS?')),
                ),
                actions: closing ? null : [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text(AppStrings.t('Cancel', 'ยกเลิก', 'Batal')),
                  ),
                  FilledButton(
                    onPressed: exit,
                    child: Text(AppStrings.t('Exit', 'ตกลง', 'Keluar')),
                  ),
                ],
              ),
            );
          },
        ),
      );
    } finally {
      _exitDialogOpen = false;
    }
  }

  void _selectTab(int index) {
    if (index < 0 || index >= _tabCount) return;
    if (index != _index) {
      for (final position in _scrollControllers[_index].positions.toList()) {
        position.jumpTo(position.minScrollExtent);
      }
      PayWalletCard.resetAllToFront();
      _attendanceTabActive.value = index == 0;
      _technicianTabActive.value = _isTechnician && index == 1;
      setState(() {
        _visitedTabs.add(index);
        _index = index;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _revisionTimer?.cancel();
    AttendanceService.attendanceUpdatedNotifier.removeListener(
      _onAttendanceUpdatedSignal,
    );
    TechnicianService.returnedReportCount.removeListener(
      _onReturnedReportCountChanged,
    );
    _attendanceTabActive.dispose();
    _technicianTabActive.dispose();
    _attendanceRefreshTick.dispose();
    _pendingSelectJobNotifier.dispose();
    for (final controller in _scrollControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  List<Widget> get _scopedTabs => [
    for (var i = 0; i < _tabCount; i++)
      _visitedTabs.contains(i)
          ? TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: i == _index ? 1 : 0),
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              child: TickerMode(
                enabled: i == _index,
                child: PrimaryScrollController(
                  controller: _scrollControllers[i],
                  child: _cachedTabs[i] ??= _buildTab(i),
                ),
              ),
              builder: (context, progress, child) => Transform.translate(
                offset: Offset(0, 10 * (1 - progress)),
                child: child,
              ),
            )
          : const SizedBox.shrink(),
  ];

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_scaffoldKey.currentState?.isDrawerOpen == true) {
          _scaffoldKey.currentState?.closeDrawer();
          return;
        }
        if (_index != 0) {
          _selectTab(0);
          return;
        }
        unawaited(_confirmExit());
      },
      child: ListenableBuilder(
        listenable: _shellListenable,
        builder: (context, _) {
          if (AppBreakpoints.isDesktop(context)) {
            return Scaffold(
              backgroundColor: AppColors.primary,
              body: Column(
                children: [
                  const _NetworkHealthBanner(),
                  Expanded(
                    child: Row(
                      children: [
                        AppSideNav(
                          currentIndex: _index,
                          onTap: _selectTab,
                          includeTechnician: _isTechnician,
                          showAttendanceBadge: _attendanceWindowDue,
                          showTechnicianBadge: _technicianActionDue,
                          technicianWorking: _technicianWorking,
                        ),
                        Expanded(
                          child: IndexedStack(index: _index, children: _scopedTabs),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }
          return Scaffold(
            key: _scaffoldKey,
            backgroundColor: AppColors.primary,
            extendBody: true,
            drawer: const AppQuickDrawer(),
            body: Column(
              children: [
                const _NetworkHealthBanner(),
                Expanded(
                  child: IndexedStack(index: _index, children: _scopedTabs),
                ),
              ],
            ),
            bottomNavigationBar: AppBottomNav(
              currentIndex: _index,
              onTap: _selectTab,
              includeTechnician: _isTechnician,
              showAttendanceBadge: _attendanceWindowDue,
              showTechnicianBadge: _technicianActionDue,
              technicianWorking: _technicianWorking,
            ),
          );
        },
      ),
    );
  }
}

class _NetworkHealthBanner extends StatefulWidget {
  const _NetworkHealthBanner();

  @override
  State<_NetworkHealthBanner> createState() => _NetworkHealthBannerState();
}

class _NetworkHealthBannerState extends State<_NetworkHealthBanner> {
  bool _probing = false;

  Future<void> _retry() async {
    if (_probing) return;
    setState(() => _probing = true);
    try {
      await NetworkStatusService.probeConnectivity();
    } finally {
      if (mounted) setState(() => _probing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<NetworkHealth>(
      valueListenable: NetworkStatusService.healthNotifier,
      builder: (context, health, _) {
        if (health == NetworkHealth.online) {
          return const SizedBox.shrink();
        }
        final isOffline = health == NetworkHealth.offline;
        final bg = isOffline ? AppColors.error : AppColors.warning;
        return Material(
          key: const Key('network-health-banner'),
          color: bg,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              child: Row(
                children: [
                  Icon(
                    isOffline
                        ? Icons.wifi_off_rounded
                        : Icons.signal_wifi_statusbar_connected_no_internet_4_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const DeviceCheckScreen(),
                          ),
                        );
                      },
                      child: Text(
                        isOffline
                            ? AppStrings.t(
                                'EMS server unreachable — offline or under maintenance',
                                'ติดต่อเซิร์ฟเวอร์ EMS ไม่ได้ (เน็ตหลุดหรือเซิร์ฟเวอร์ปิดปรับปรุง)',
                                'Pelayan EMS tidak dapat dihubungi (luar talian / penyelenggaraan)',
                              )
                            : AppStrings.t(
                                'EMS server responding slowly — check connection',
                                'เซิร์ฟเวอร์ EMS ตอบสนองช้า กรุณาตรวจสอบการเชื่อมต่อ',
                                'Pelayan EMS perlahan — semak sambungan',
                              ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    key: const Key('network-health-retry'),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.20),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                    ),
                    onPressed: _probing ? null : _retry,
                    child: Text(
                      _probing
                          ? '...'
                          : AppStrings.t('Retry', 'ลองใหม่', 'Cuba lagi'),
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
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
}
