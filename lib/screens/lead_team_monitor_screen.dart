import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../services/technician_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ambient_panel.dart';
import '../widgets/shimmer_box.dart';
import '../widgets/status_banner.dart';
import '../widgets/status_chip.dart';
import 'technician_history_screen.dart';

/// Supervisory dashboard for Lead Technicians and Admins to monitor live
/// crew status (`ON SITE` vs idle), job completion percentages, and work
/// report submission status with one-tap report inspection.
class LeadTeamMonitorScreen extends StatefulWidget {
  const LeadTeamMonitorScreen({super.key});

  @override
  State<LeadTeamMonitorScreen> createState() => _LeadTeamMonitorScreenState();
}

class _LeadTeamMonitorScreenState extends State<LeadTeamMonitorScreen> {
  static const int _pageSize = 5;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  LeadTeamOverviewData? _data;
  bool _loading = true;
  String? _error;
  String _query = '';
  String _jobFilter = 'all'; // all | on_site | pending | submitted | returned
  int _activeTab = 0; // 0 = Jobs, 1 = Crew
  int _currentPage = 0;
  Timer? _elapsedTicker;
  DateTime _now = DateTime.now();

  TextStyle get _bodyStyle => TextStyle(
    fontFamily: 'IBMPlexSansThai',
    color: AppColors.neutral,
    letterSpacing: 0.0,
  );

  @override
  void initState() {
    super.initState();
    _load();
    _elapsedTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _elapsedTicker?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_data == null) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final overview = await TechnicianService.getLeadTeamOverview();
      if (!mounted) return;
      setState(() {
        _data = overview;
        _loading = false;
        _error = null;
        _currentPage = 0;
        _now = DateTime.now();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = AppStrings.friendlyError(e);
      });
    }
  }

  String _formatElapsed(String? iso) {
    if (iso == null || iso.isEmpty) return '--';
    final started = DateTime.tryParse(iso)?.toUtc();
    if (started == null) return '--';
    final diff = _now.toUtc().difference(started);
    if (diff.isNegative) return '0m';
    final hours = diff.inHours;
    final mins = diff.inMinutes.remainder(60);
    if (hours > 0) return '${hours}h ${mins}m';
    return '${mins}m';
  }

  String _formatUpdatedTime(DateTime dt) {
    final bkk = dt.toUtc().add(const Duration(hours: 7));
    return '${bkk.hour.toString().padLeft(2, '0')}:${bkk.minute.toString().padLeft(2, '0')}';
  }

  void _selectKpiFilter(String filter) {
    HapticFeedback.selectionClick();
    setState(() {
      _activeTab = 0;
      _currentPage = 0;
      _jobFilter = _jobFilter == filter ? 'all' : filter;
    });
  }

  void _goToPage(int page, int totalPages) {
    final clamped = page.clamp(0, totalPages - 1);
    if (clamped == _currentPage) return;
    HapticFeedback.selectionClick();
    setState(() => _currentPage = clamped);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  List<LeadTeamJobProgress> get _filteredJobs {
    final jobs = _data?.jobs ?? const <LeadTeamJobProgress>[];
    final q = _query.trim().toLowerCase();
    return jobs
        .where((j) {
          switch (_jobFilter) {
            case 'on_site':
              if (!j.isOnSite) return false;
              break;
            case 'pending':
              if (j.reportState != LeadReportState.pendingReport) return false;
              break;
            case 'submitted':
              if (j.reportState != LeadReportState.submitted) return false;
              break;
            case 'returned':
              if (j.reportState != LeadReportState.needsRevision) return false;
              break;
          }
          if (q.isEmpty) return true;
          return j.jobCode.toLowerCase().contains(q) ||
              j.title.toLowerCase().contains(q) ||
              (j.vesselOrProject?.toLowerCase().contains(q) ?? false) ||
              j.assignedTechnicians.any((n) => n.toLowerCase().contains(q));
        })
        .toList(growable: false);
  }

  List<LeadTeamMemberStatus> get _filteredMembers {
    final members = _data?.members ?? const <LeadTeamMemberStatus>[];
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return members;
    return members
        .where(
          (m) =>
              m.name.toLowerCase().contains(q) ||
              (m.activeJobCode?.toLowerCase().contains(q) ?? false) ||
              (m.activeJobTitle?.toLowerCase().contains(q) ?? false),
        )
        .toList(growable: false);
  }

  Future<void> _openReport(LeadTeamJobProgress job) async {
    final report = job.latestReport;
    if (report == null) return;
    HapticFeedback.selectionClick();
    final label = (report.reportNumber != null && report.reportNumber!.isNotEmpty)
        ? report.reportNumber!
        : (report.reportId != null && report.reportId!.isNotEmpty)
        ? '#${report.reportId!.substring(0, math.min(8, report.reportId!.length)).toUpperCase()}'
        : job.jobCode;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TechnicianReportDetailScreen(
          item: report,
          isAdmin: true,
          reportLabel: label,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final jobs = _filteredJobs;
    final members = _filteredMembers;

    return Scaffold(
      key: const Key('lead-team-monitor-screen'),
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.neutral,
        elevation: 0,
        title: Text(
          AppStrings.t(
            'Team Monitor',
            'ติดตามงานทีมช่าง',
            'Pantauan Pasukan',
          ),
          style: TextStyle(
            color: AppColors.neutral,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            key: const Key('lead-monitor-refresh'),
            tooltip: AppStrings.t('Refresh', 'รีเฟรช', 'Muat semula'),
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.secondary,
          onRefresh: _load,
          child: _loading && data == null
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: const [
                    ShimmerCardSkeleton(height: 168),
                    SizedBox(height: 14),
                    ShimmerCardSkeleton(height: 112),
                    SizedBox(height: 12),
                    ShimmerCardSkeleton(height: 112),
                  ],
                )
              : ListView(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  children: [
                    if (data != null) ...[
                      _buildCommandHero(data),
                      const SizedBox(height: 14),
                    ],
                    if (_error != null) ...[
                      StatusBanner(
                        variant: StatusVariant.error,
                        message: _error!,
                      ),
                      const SizedBox(height: 10),
                      Center(
                        child: OutlinedButton.icon(
                          onPressed: _load,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(
                            AppStrings.t('Retry', 'ลองใหม่', 'Cuba lagi'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (data != null) ...[
                      _buildSegmentedTabs(data),
                      const SizedBox(height: 12),
                      _buildSearchField(),
                      const SizedBox(height: 10),
                      if (_activeTab == 0) ...[
                        _buildFilterChips(),
                        const SizedBox(height: 12),
                        if (jobs.isEmpty)
                          _emptyState(
                            icon: Icons.assignment_outlined,
                            title: AppStrings.t(
                              'No matching jobs',
                              'ไม่พบงานที่ตรงเงื่อนไข',
                              'Tiada kerja sepadan',
                            ),
                            subtitle: AppStrings.t(
                              'Try clearing the filter or search query.',
                              'ลองล้างตัวกรองหรือคำค้นหาเพื่อดูรายการทั้งหมด',
                              'Cuba kosongkan penapis atau carian.',
                            ),
                          )
                        else ...[
                          ..._buildPaginatedJobs(jobs),
                        ],
                      ] else ...[
                        if (members.isEmpty)
                          _emptyState(
                            icon: Icons.groups_outlined,
                            title: AppStrings.t(
                              'No crew data found',
                              'ไม่พบรายชื่อช่างในระบบ',
                              'Tiada data kru dijumpai',
                            ),
                            subtitle: AppStrings.t(
                              'Crew status appears once jobs or sessions are assigned.',
                              'สถานะช่างจะแสดงเมื่อมีการมอบหมายงานหรือเริ่มงานในระบบ',
                              'Status kru akan dipaparkan apabila kerja ditugaskan.',
                            ),
                          )
                        else
                          for (final member in members)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _buildMemberCard(member),
                            ),
                      ],
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildCommandHero(LeadTeamOverviewData data) {
    final hasLive = data.onSiteCount > 0;
    return AmbientPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(
                    color: AppColors.secondary.withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.radar_rounded,
                      size: 13,
                      color: AppColors.secondary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      AppStrings.t('LEAD COMMAND', 'หัวหน้าช่าง', 'KETUA TEKNIKAL'),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: AppColors.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (hasLive) ...[
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Color(0xFF10B981),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  'LIVE',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF6EE7B7),
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                _formatUpdatedTime(data.fetchedAt),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onNeutralMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(
                width: 78,
                height: 78,
                child: CustomPaint(
                  painter: _ProgressRingPainter(
                    percent: data.overallProgressPercent,
                    trackColor: Colors.white.withValues(alpha: 0.14),
                    progressColor: AppColors.secondary,
                  ),
                  child: Center(
                    child: Text(
                      '${data.overallProgressPercent}%',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.t(
                        'Overall Team Progress',
                        'ความคืบหน้าภาพรวมทีม',
                        'Kemajuan Keseluruhan',
                      ),
                      style: _bodyStyle.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      AppStrings.t(
                        '${data.jobs.length} tracked jobs · ${data.members.length} technicians',
                        'ติดตาม ${data.jobs.length} งาน · ช่าง ${data.members.length} คน',
                        '${data.jobs.length} kerja · ${data.members.length} juruteknik',
                      ),
                      style: _bodyStyle.copyWith(
                        fontSize: 12,
                        color: AppColors.onNeutralMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _kpiPill(
                  filterKey: 'on_site',
                  value: '${data.onSiteCount}',
                  label: AppStrings.t('ON SITE', 'กำลังทำ', 'AKTIF'),
                  dotColor: const Color(0xFF10B981),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _kpiPill(
                  filterKey: 'pending',
                  value: '${data.pendingReportCount}',
                  label: AppStrings.t('Pending', 'รอรายงาน', 'Menunggu'),
                  dotColor: const Color(0xFFF59E0B),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _kpiPill(
                  filterKey: 'submitted',
                  value: '${data.submittedCount}',
                  label: AppStrings.t('Submitted', 'ส่งแล้ว', 'Dihantar'),
                  dotColor: AppColors.secondary,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _kpiPill(
                  filterKey: 'returned',
                  value: '${data.returnedCount}',
                  label: AppStrings.t('Returned', 'ตีกลับ', 'Dikembalikan'),
                  dotColor: const Color(0xFFEF4444),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kpiPill({
    required String filterKey,
    required String value,
    required String label,
    required Color dotColor,
  }) {
    final active = _activeTab == 0 && _jobFilter == filterKey;
    return GestureDetector(
      key: Key('lead-kpi-$filterKey'),
      onTap: () => _selectKpiFilter(filterKey),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        decoration: BoxDecoration(
          color: active
              ? Colors.white.withValues(alpha: 0.22)
              : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active
                ? dotColor
                : Colors.white.withValues(alpha: 0.14),
            width: active ? 1.4 : 1,
          ),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _bodyStyle.copyWith(
                fontSize: 10.2,
                fontWeight: FontWeight.w700,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSegmentedTabs(LeadTeamOverviewData data) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: _segmentTab(
              key: const Key('lead-tab-jobs'),
              selected: _activeTab == 0,
              icon: Icons.assignment_outlined,
              label: AppStrings.t(
                'Jobs (${data.jobs.length})',
                'ใบงาน (${data.jobs.length})',
                'Kerja (${data.jobs.length})',
              ),
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _activeTab = 0);
              },
            ),
          ),
          Expanded(
            child: _segmentTab(
              key: const Key('lead-tab-crew'),
              selected: _activeTab == 1,
              icon: Icons.groups_rounded,
              label: AppStrings.t(
                'Crew (${data.members.length})',
                'ทีมช่าง (${data.members.length})',
                'Kru (${data.members.length})',
              ),
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _activeTab = 1);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _segmentTab({
    required Key key,
    required bool selected,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.neutral : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? AppColors.onNeutral : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: _bodyStyle.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.onNeutral : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: (v) => setState(() {
        _query = v;
        _currentPage = 0;
      }),
      style: _bodyStyle.copyWith(fontSize: 13.5),
      decoration: InputDecoration(
        hintText: _activeTab == 0
            ? AppStrings.t(
                'Search job code, vessel, or technician...',
                'ค้นหารหัสงาน ชื่อเรือ หรือชื่อช่าง...',
                'Cari kod kerja, kapal atau juruteknik...',
              )
            : AppStrings.t(
                'Search technician name or active job...',
                'ค้นหาชื่อช่างหรืองานที่กำลังทำ...',
                'Cari nama juruteknik atau kerja aktif...',
              ),
        hintStyle: _bodyStyle.copyWith(
          fontSize: 13,
          color: AppColors.textSecondary.withValues(alpha: 0.8),
        ),
        prefixIcon: Icon(
          Icons.search_rounded,
          color: AppColors.textSecondary,
          size: 20,
        ),
        suffixIcon: _query.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _query = '';
                    _currentPage = 0;
                  });
                },
              )
            : null,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 11,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: AppColors.cardBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: AppColors.cardBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderSide: BorderSide(color: AppColors.secondary, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    final filters = [
      ('all', AppStrings.t('All', 'ทั้งหมด', 'Semua')),
      ('on_site', AppStrings.t('ON SITE', 'กำลังทำ', 'AKTIF')),
      ('pending', AppStrings.t('Pending Report', 'รอส่งรายงาน', 'Menunggu')),
      ('submitted', AppStrings.t('Submitted', 'ส่งรายงานแล้ว', 'Dihantar')),
      ('returned', AppStrings.t('Needs Revision', 'ถูกตีกลับ', 'Perlu Semakan')),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final f in filters)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: Key('lead-filter-${f.$1}'),
                selected: _jobFilter == f.$1,
                showCheckmark: false,
                backgroundColor: AppColors.surface,
                selectedColor: AppColors.neutral,
                side: BorderSide(
                  color: _jobFilter == f.$1
                      ? AppColors.neutral
                      : AppColors.cardBorder,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                label: Text(
                  f.$2,
                  style: _bodyStyle.copyWith(
                    fontSize: 12.2,
                    fontWeight: FontWeight.w700,
                    color: _jobFilter == f.$1
                        ? AppColors.onNeutral
                        : AppColors.neutral,
                  ),
                ),
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _jobFilter = f.$1;
                    _currentPage = 0;
                  });
                },
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _buildPaginatedJobs(List<LeadTeamJobProgress> jobs) {
    final totalPages = (jobs.length / _pageSize).ceil();
    final safePage = _currentPage.clamp(0, totalPages - 1);
    final start = safePage * _pageSize;
    final end = math.min(start + _pageSize, jobs.length);
    final pageItems = jobs.sublist(start, end);

    return [
      for (final job in pageItems)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _buildJobCard(job),
        ),
      if (jobs.length > _pageSize)
        _buildPaginationBar(
          safePage: safePage,
          totalPages: totalPages,
          startIndex: start,
          endIndex: end,
          totalCount: jobs.length,
        ),
    ];
  }

  Widget _buildPaginationBar({
    required int safePage,
    required int totalPages,
    required int startIndex,
    required int endIndex,
    required int totalCount,
  }) {
    final canPrev = safePage > 0;
    final canNext = safePage + 1 < totalPages;
    return Container(
      key: const Key('lead-pagination-bar'),
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          SizedBox(
            height: 44,
            child: OutlinedButton.icon(
              key: const Key('lead-page-prev'),
              onPressed: canPrev ? () => _goToPage(safePage - 1, totalPages) : null,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.neutral,
                side: BorderSide(color: AppColors.cardBorder),
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              icon: const Icon(Icons.chevron_left_rounded, size: 18),
              label: Text(
                AppStrings.t('Prev', 'ก่อนหน้า', 'Sebelumnya'),
                style: _bodyStyle.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  '${safePage + 1} / $totalPages',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: AppColors.neutral,
                  ),
                ),
                Text(
                  '${startIndex + 1}–$endIndex / $totalCount',
                  style: _bodyStyle.copyWith(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: FilledButton.icon(
              key: const Key('lead-page-next'),
              onPressed: canNext ? () => _goToPage(safePage + 1, totalPages) : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.neutral,
                foregroundColor: AppColors.onNeutral,
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.chevron_right_rounded, size: 18),
              label: Text(
                AppStrings.t('Next', 'ถัดไป', 'Seterusnya'),
                style: _bodyStyle.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: canNext ? AppColors.onNeutral : AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJobCard(LeadTeamJobProgress job) {
    final Color headerTint;
    final Color avatarBg;
    final String statusLabel;
    final ChipVariant chipVariant;
    final Color barColor;

    if (job.isOnSite) {
      headerTint = const Color(0xFF10B981).withValues(alpha: 0.12);
      avatarBg = const Color(0xFF059669);
      statusLabel = AppStrings.t('ON SITE', 'กำลังทำ', 'AKTIF');
      chipVariant = ChipVariant.active;
      barColor = const Color(0xFF059669);
    } else if (job.reportState == LeadReportState.needsRevision) {
      headerTint = AppColors.error.withValues(alpha: 0.10);
      avatarBg = AppColors.error;
      statusLabel = AppStrings.t('NEEDS REVISION', 'ถูกตีกลับ', 'PERLU SEMAKAN');
      chipVariant = ChipVariant.error;
      barColor = AppColors.error;
    } else if (job.reportState == LeadReportState.pendingReport) {
      headerTint = AppColors.warning.withValues(alpha: 0.12);
      avatarBg = AppColors.warning;
      statusLabel = AppStrings.t('PENDING REPORT', 'รอส่งรายงาน', 'MENUNGGU');
      chipVariant = ChipVariant.warning;
      barColor = AppColors.warning;
    } else if (job.reportState == LeadReportState.submitted) {
      headerTint = AppColors.secondary.withValues(alpha: 0.11);
      avatarBg = AppColors.neutral;
      statusLabel = AppStrings.t('SUBMITTED', 'ส่งรายงานแล้ว', 'DIHANTAR');
      chipVariant = ChipVariant.success;
      barColor = job.progressPercent >= 100
          ? const Color(0xFF059669)
          : AppColors.secondary;
    } else {
      headerTint = AppColors.primary;
      avatarBg = AppColors.textSecondary;
      statusLabel = AppStrings.t('NOT STARTED', 'ยังไม่เริ่ม', 'BELUM MULA');
      chipVariant = ChipVariant.info;
      barColor = AppColors.secondary;
    }

    final primaryTech = job.assignedTechnicians.isNotEmpty
        ? job.assignedTechnicians.first
        : null;
    final extraCrewCount = job.assignedTechnicians.length > 1
        ? job.assignedTechnicians.length - 1
        : 0;
    final initial = primaryTech != null && primaryTech.trim().isNotEmpty
        ? primaryTech.trim()[0].toUpperCase()
        : '?';

    return Container(
      key: Key('lead-job-card-${job.jobId}'),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(color: AppColors.cardBorder),
        boxShadow: [
          BoxShadow(
            color: AppColors.neutral.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Focal Point 1: Prominent Technician Header Band + Status Chip
          Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
            color: headerTint,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: avatarBg,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              primaryTech ??
                                  AppStrings.t(
                                    'Unassigned',
                                    'ยังไม่ระบุช่าง',
                                    'Belum ditugaskan',
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _bodyStyle.copyWith(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: primaryTech != null
                                    ? AppColors.neutral
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                          if (extraCrewCount > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.neutral,
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                              child: Text(
                                '+$extraCrewCount',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.onNeutral,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (job.isOnSite && job.activeCheckInAt != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.timer_outlined,
                              size: 12,
                              color: Color(0xFF059669),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              _formatElapsed(job.activeCheckInAt),
                              style: _bodyStyle.copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF059669),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StatusChip(label: statusLabel, variant: chipVariant),
              ],
            ),
          ),
          // Focal Point 2: Job Code + Title + Big 22px % Readout
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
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
                            job.jobCode,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: AppColors.neutral,
                            ),
                          ),
                          if (job.title.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              job.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: _bodyStyle.copyWith(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.neutral.withValues(alpha: 0.88),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${job.progressPercent}%',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: barColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                if (job.vesselOrProject != null &&
                    job.vesselOrProject!.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(
                        Icons.directions_boat_outlined,
                        size: 14,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          job.vesselOrProject!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _bodyStyle.copyWith(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    value: job.progressPercent / 100.0,
                    minHeight: 8,
                    backgroundColor: AppColors.primary,
                    color: barColor,
                  ),
                ),
              ],
            ),
          ),
          // Focal Point 3: Footer with report status + View Report CTA
          if (job.latestReport != null || job.isOnSite) ...[
            Divider(height: 1, color: AppColors.cardBorder),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 9, 12, 9),
              child: Row(
                children: [
                  Icon(
                    job.latestReport != null
                        ? Icons.verified_outlined
                        : Icons.pending_actions_outlined,
                    size: 15,
                    color: job.latestReport != null
                        ? const Color(0xFF059669)
                        : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      job.latestReport != null
                          ? AppStrings.t(
                              'Work report submitted',
                              'ส่งรายงานแล้ว',
                              'Laporan dihantar',
                            )
                          : AppStrings.t(
                              'Waiting for report',
                              'รอรายงานหลังจบงาน',
                              'Menunggu laporan',
                            ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _bodyStyle.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  if (job.latestReport != null)
                    FilledButton.icon(
                      key: Key('lead-view-report-${job.jobId}'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.neutral,
                        foregroundColor: AppColors.onNeutral,
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                      onPressed: () => _openReport(job),
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.chevron_right_rounded, size: 17),
                      label: Text(
                        AppStrings.t(
                          'View Report',
                          'ดูรายงาน',
                          'Lihat Laporan',
                        ),
                        style: _bodyStyle.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.onNeutral,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMemberCard(LeadTeamMemberStatus member) {
    final initial = member.name.trim().isNotEmpty
        ? member.name.trim()[0].toUpperCase()
        : 'T';
    return Container(
      key: Key('lead-member-card-${member.name}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(
          color: member.isOnSite
              ? const Color(0xFF10B981).withValues(alpha: 0.45)
              : AppColors.cardBorder,
        ),
      ),
      child: Row(
        children: [
          Stack(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: member.isOnSite
                    ? const Color(0xFF059669)
                    : AppColors.neutral,
                child: Text(
                  initial,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: member.isOnSite
                        ? const Color(0xFF10B981)
                        : AppColors.textSecondary.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.surface, width: 2),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        member.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _bodyStyle.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (member.isOnSite)
                      Text(
                        '· ${_formatElapsed(member.activeCheckInAt)}',
                        style: _bodyStyle.copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF059669),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  member.isOnSite
                      ? '${member.activeJobCode ?? 'JOB'}'
                          '${member.activeJobTitle != null && member.activeJobTitle!.isNotEmpty ? ' · ${member.activeJobTitle}' : ''}'
                      : AppStrings.t(
                          'Idle / Not on site',
                          'ว่าง / ยังไม่ได้เริ่มงาน',
                          'Tidak aktif',
                        ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _bodyStyle.copyWith(
                    fontSize: 12.2,
                    color: member.isOnSite
                        ? const Color(0xFF059669)
                        : AppColors.textSecondary,
                    fontWeight: member.isOnSite
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  children: [
                    _miniStat(
                      label: AppStrings.t('Done', 'จบวันนี้', 'Selesai'),
                      value: '${member.completedToday}',
                    ),
                    _miniStat(
                      label: AppStrings.t('Pending', 'รอรายงาน', 'Menunggu'),
                      value: '${member.pendingReportCount}',
                      color: member.pendingReportCount > 0
                          ? AppColors.warning
                          : null,
                    ),
                    _miniStat(
                      label: AppStrings.t('Reports', 'ส่งแล้ว', 'Laporan'),
                      value: '${member.submittedReportCount}',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStat({
    required String label,
    required String value,
    Color? color,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$value ',
          style: _bodyStyle.copyWith(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: color ?? AppColors.neutral,
          ),
        ),
        Text(
          label,
          style: _bodyStyle.copyWith(
            fontSize: 11.5,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.surface),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 36, color: AppColors.textSecondary),
          const SizedBox(height: 10),
          Text(
            title,
            style: _bodyStyle.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: _bodyStyle.copyWith(
              fontSize: 12.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressRingPainter extends CustomPainter {
  const _ProgressRingPainter({
    required this.percent,
    required this.trackColor,
    required this.progressColor,
  });

  final int percent;
  final Color trackColor;
  final Color progressColor;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (math.min(size.width, size.height) - stroke) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    final sweep = (percent.clamp(0, 100) / 100.0) * 2 * math.pi;
    if (sweep > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweep,
        false,
        progressPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressRingPainter oldDelegate) =>
      oldDelegate.percent != percent ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.progressColor != progressColor;
}
