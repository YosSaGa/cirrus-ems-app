import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../services/app_preferences_service.dart';
import '../services/app_update_service.dart';
import '../services/auth_service.dart';
import '../services/biometric_service.dart';
import '../services/language_service.dart';
import '../services/shift_reminder_service.dart';
import '../services/theme_service.dart';
import '../services/technician_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_update_dialog.dart';
import '../widgets/dynamic_island_toast.dart';
import '../widgets/fade_slide_entry.dart';
import '../widgets/marine_motion_loaders.dart';
import 'appearance_settings_screen.dart';
import 'changelog_screen.dart';
import 'device_check_screen.dart';
import 'credits_screen.dart';
import 'help_faq_screen.dart';
import 'language_settings_screen.dart';
import 'lead_team_monitor_screen.dart';
import 'leave_approval_screen.dart';
import 'payroll_management_screen.dart';
import 'storage_cache_screen.dart';
import 'technician_history_screen.dart';
import 'technician_manual_screen.dart';

export 'appearance_settings_screen.dart';
export 'device_check_screen.dart';
export 'language_settings_screen.dart';
export 'payroll_management_screen.dart';
export 'storage_cache_screen.dart';
export 'technician_history_screen.dart';
export 'technician_manual_screen.dart';
export 'theme_settings_screen.dart';

/// Main settings menu screen.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _canManagePayroll = false;
  bool _canApproveLeave = false;
  bool _isTechnician = false;
  bool _canViewTechHistory = false;
  bool _isLeadTechnician = false;
  int _versionTaps = 0;
  DateTime? _lastVersionTap;
  bool _creditsOpen = false;
  bool _togglingPowerSaver = false;

  Future<void> _togglePowerSaver(bool enabled) async {
    if (_togglingPowerSaver) return;
    _togglingPowerSaver = true;
    final isWidgetTest =
        WidgetsBinding.instance.runtimeType.toString().contains('Test');
    try {
      if (!isWidgetTest && mounted) {
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => PopScope(
            canPop: false,
            child: AlertDialog(
              backgroundColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.surface),
              ),
              content: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const MarinePortholeLoader(size: 56),
                    const SizedBox(height: 16),
                    Text(
                      enabled
                          ? AppStrings.t(
                              'Applying Power Saver Mode...',
                              'กำลังเปิดโหมดประหยัดพลังงาน...',
                              'Mengaktifkan Mod Jimat Kuasa...',
                            )
                          : AppStrings.t(
                              'Restoring Standard Mode...',
                              'กำลังกลับสู่โหมดแอนิเมชันปกติ...',
                              'Memulihkan Mod Standard...',
                            ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'IBMPlexSansThai',
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.neutral,
                        letterSpacing: 0.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await Future<void>.delayed(const Duration(seconds: 3));
        if (mounted) {
          Navigator.of(context, rootNavigator: true).pop();
        }
      }
      await AppPreferencesService.setPowerSaverEnabled(enabled);
      if (!mounted) return;
      if (AppPreferencesService.hapticsEnabled) {
        HapticFeedback.lightImpact();
      }
      DynamicIslandToast.show(
        context,
        tone: DynamicIslandTone.success,
        icon: enabled ? Icons.battery_saver_rounded : Icons.auto_awesome_rounded,
        badge: enabled
            ? AppStrings.t('POWER SAVER ON', 'เปิดโหมดประหยัดแล้ว', 'JIMAT KUASA AKTIF')
            : AppStrings.t('STANDARD MODE', 'โหมดปกติแล้ว', 'MOD STANDARD'),
        title: enabled
            ? AppStrings.t(
                'Power Saver Mode enabled',
                'เปิดโหมดประหยัดพลังงานเรียบร้อยแล้ว',
                'Mod Jimat Kuasa diaktifkan',
              )
            : AppStrings.t(
                'Standard animations restored',
                'กลับสู่โหมดแอนิเมชันปกติเรียบร้อยแล้ว',
                'Animasi standard dipulihkan',
              ),
        subtitle: enabled
            ? AppStrings.t(
                'Animations reduced for faster check-in & battery saving.',
                'ลดแอนิเมชันเพื่อประหยัดแบตและลงเวลาไวขึ้น',
                'Animasi dikurangkan untuk daftar masuk lebih pantas.',
              )
            : AppStrings.t(
                'Full smooth animations are now active.',
                'เปิดใช้งานแอนิเมชันเต็มรูปแบบแล้ว',
                'Animasi lancar penuh kini aktif.',
              ),
      );
    } finally {
      _togglingPowerSaver = false;
    }
  }

  Future<void> _tapVersion() async {
    final now = DateTime.now();
    if (_lastVersionTap == null ||
        now.difference(_lastVersionTap!) > const Duration(seconds: 1)) {
      _versionTaps = 0;
    }
    _lastVersionTap = now;
    _versionTaps++;
    if (_versionTaps < 10 || _creditsOpen) return;
    _versionTaps = 0;
    _lastVersionTap = null;
    _creditsOpen = true;
    if (AppPreferencesService.hapticsEnabled) HapticFeedback.mediumImpact();
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => const CreditsScreen()),
      );
    } finally {
      _creditsOpen = false;
    }
  }

  @override
  void initState() {
    super.initState();
    _loadPermissions();
  }

  Future<void> _loadPermissions() async {
    final results = await Future.wait([
      AuthService.canManagePayroll(),
      AuthService.canApproveLeave(),
      AuthService.isTechnician(),
      AuthService.canViewTechnicianHistory(),
      AuthService.isLeadTechnician(),
    ]);
    final allowedPayroll = results[0];
    final allowedLeave = results[1];
    final isTech = results[2];
    final canViewHistory = results[3];
    final isLead = results[4];
    if (mounted &&
        (allowedPayroll != _canManagePayroll ||
            allowedLeave != _canApproveLeave ||
            isTech != _isTechnician ||
            canViewHistory != _canViewTechHistory ||
            isLead != _isLeadTechnician)) {
      setState(() {
        _canManagePayroll = allowedPayroll;
        _canApproveLeave = allowedLeave;
        _isTechnician = isTech;
        _canViewTechHistory = canViewHistory;
        _isLeadTechnician = isLead;
      });
    }
  }

  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
        color: AppColors.textSecondary,
      ),
    ),
  );

  Widget _groupCard(List<Widget> children) => Container(
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.surface),
      border: Border.all(color: AppColors.cardBorder),
      boxShadow: [
        BoxShadow(
          color: AppColors.neutral.withValues(alpha: 0.03),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );

  Widget _settingsItem({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.secondary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: AppColors.secondary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.neutral,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        ThemeService.themeModeNotifier,
        ThemeService.payCardStyleNotifier,
        LanguageService.languageNotifier,
        AppPreferencesService.hapticsEnabledNotifier,
        AppPreferencesService.jobAlertsEnabledNotifier,
        AppPreferencesService.soundEffectsEnabledNotifier,
        AppPreferencesService.powerSaverEnabledNotifier,
        BiometricService.biometricLockEnabledNotifier,
        ShiftReminderService.shiftRemindersEnabledNotifier,
      ]),
      builder: (context, _) {
        final activeMode = ThemeService.currentMode;
        final activeCard = ThemeService.currentPayCardStyle;
        final activeLanguage = LanguageService.currentLanguage;
        final cardName = AppStrings.isThai
            ? activeCard.nameTh
            : activeCard.nameEn;
        return Scaffold(
          backgroundColor: AppColors.primary,
          appBar: AppBar(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.neutral,
            iconTheme: IconThemeData(color: AppColors.neutral),
            title: Text(AppStrings.t('Settings', 'ตั้งค่า')),
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  appTabBottomPadding(context),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: appContentMaxWidth(context),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // PREFERENCES
                      FadeSlideEntry(
                        yOffset: 8,
                        child: _sectionLabel(
                          AppStrings.t('PREFERENCES', 'การปรับแต่ง'),
                        ),
                      ),
                      FadeSlideEntry(
                        yOffset: 10,
                        child: _groupCard([
                          _settingsItem(
                            icon: Icons.palette_outlined,
                            title: AppStrings.t('Appearance', 'รูปลักษณ์'),
                            subtitle:
                                '${AppStrings.themeTitle(activeMode)} · $cardName',
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textSecondary,
                              size: 22,
                            ),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      const AppearanceSettingsScreen(),
                                ),
                              );
                            },
                          ),
                        ]),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // SYSTEM
                      FadeSlideEntry(
                        yOffset: 12,
                        child: _sectionLabel(
                          AppStrings.t('SYSTEM', 'ระบบ'),
                        ),
                      ),
                      FadeSlideEntry(
                        yOffset: 14,
                        child: _groupCard([
                          _settingsItem(
                            icon: Icons.language_rounded,
                            title: AppStrings.t('Language', 'ภาษา'),
                            subtitle: activeLanguage.displayName,
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.textSecondary,
                              size: 22,
                            ),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        const LanguageSettingsScreen(),
                                  ),
                                );
                              },
                            ),
                            Divider(height: 1, color: AppColors.cardBorder),
                            _settingsItem(
                              icon: Icons.health_and_safety_outlined,
                              title: AppStrings.t(
                                'Device & Connection Check',
                                'ตรวจกล้อง GPS และเซิร์ฟเวอร์',
                                'Semak Peranti & Sambungan',
                              ),
                              subtitle: AppStrings.t(
                                'Check server, GPS and camera access',
                                'ตรวจสอบเซิร์ฟเวอร์ สิทธิ์ GPS และกล้อง',
                                'Uji pelayan, kebenaran GPS & kamera',
                              ),
                              trailing: Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textSecondary,
                                size: 22,
                              ),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const DeviceCheckScreen(),
                                  ),
                                );
                              },
                            ),
                            Divider(height: 1, color: AppColors.cardBorder),
                            _settingsItem(
                              icon: Icons.battery_saver_rounded,
                              title: AppStrings.t(
                                'Power Saver Mode',
                                'โหมดประหยัดพลังงาน',
                                'Mod Jimat Kuasa',
                              ),
                              subtitle: AppStrings.t(
                                'Reduce animations for faster check-in & battery saving',
                                'ลดแอนิเมชันเพื่อประหยัดแบตและลงเวลาไวขึ้น',
                                'Kurangkan animasi untuk jimat bateri & daftar masuk lebih pantas',
                              ),
                              trailing: Switch.adaptive(
                                key: const Key('settings-power-saver-switch'),
                                value: AppPreferencesService.powerSaverEnabled,
                                activeThumbColor: AppColors.secondary,
                                onChanged: _togglePowerSaver,
                              ),
                            ),
                            Divider(height: 1, color: AppColors.cardBorder),
                            _settingsItem(
                              icon: Icons.vibration_rounded,
                              title: AppStrings.t(
                                'Haptic Feedback',
                                'การสั่น',
                                'Maklum Balas Haptik',
                              ),
                              subtitle: AppStrings.t(
                                'Vibrate for check-ins, taps and alerts',
                                'สั่นเมื่อกดปุ่ม ลงเวลา หรือมีการแจ้งเตือน',
                                'Getar semasa daftar masuk & amaran',
                              ),
                              trailing: Switch.adaptive(
                                key: const Key('settings-haptics-switch'),
                                value: AppPreferencesService.hapticsEnabled,
                                activeThumbColor: AppColors.secondary,
                                onChanged:
                                    AppPreferencesService.setHapticsEnabled,
                              ),
                            ),
                            Divider(height: 1, color: AppColors.cardBorder),
                            _settingsItem(
                              icon: Icons.volume_up_outlined,
                              title: AppStrings.t(
                                'Sounds & Effects',
                                'เสียงและเอฟเฟกต์',
                                'Kesan Bunyi & Animasi',
                              ),
                              subtitle: AppStrings.t(
                                'Play a sound and show an effect on success',
                                'เล่นเสียงและแสดงเอฟเฟกต์เมื่อทำรายการสำเร็จ',
                                'Mainkan bunyi & paparan pengesahan',
                              ),
                              trailing: Switch.adaptive(
                                key: const Key('settings-sound-effects-switch'),
                                value:
                                    AppPreferencesService.soundEffectsEnabled,
                                activeThumbColor: AppColors.secondary,
                                onChanged: AppPreferencesService
                                    .setSoundEffectsEnabled,
                              ),
                            ),
                            Divider(height: 1, color: AppColors.cardBorder),
                            _settingsItem(
                              icon: Icons.fingerprint_rounded,
                              title: AppStrings.t(
                                'Lock Pay Estimate',
                                'ล็อกหน้าประมาณการค่าแรง',
                                'Kunci Biometrik Gaji',
                              ),
                              subtitle: AppStrings.t(
                                'Use biometrics to open Pay Estimate',
                                'ใช้ลายนิ้วมือหรือสแกนใบหน้าก่อนดูค่าแรง',
                                'Perlukan biometrik untuk buka Anggaran Gaji',
                              ),
                              trailing: Switch.adaptive(
                                key: const Key('settings-biometric-switch'),
                                value: BiometricService.biometricLockEnabled,
                                activeThumbColor: AppColors.secondary,
                                onChanged:
                                    BiometricService.setBiometricLockEnabled,
                              ),
                            ),
                            Divider(height: 1, color: AppColors.cardBorder),
                            _settingsItem(
                              icon: Icons.alarm_on_rounded,
                              title: AppStrings.t(
                                'Shift Scan Reminders',
                                'เตือนเวลาลงงาน',
                                'Peringatan Imbas Syif',
                              ),
                              subtitle: AppStrings.t(
                                'Daily alerts at 07:55, 12:00, 13:00, 17:00',
                                'เตือนเวลา 07:55, 12:00, 13:00 และ 17:00',
                                'Peringatan harian 07:55, 12:00, 13:00, 17:00',
                              ),
                              trailing: Switch.adaptive(
                                key: const Key('settings-shift-reminders-switch'),
                                value: ShiftReminderService.enabled,
                                activeThumbColor: AppColors.secondary,
                                onChanged: ShiftReminderService.setEnabled,
                              ),
                            ),
                            if (_isTechnician) ...[
                              Divider(height: 1, color: AppColors.cardBorder),
                              _settingsItem(
                                icon: Icons.notifications_active_outlined,
                                title: AppStrings.t(
                                  'New Job Alerts',
                                  'แจ้งเตือนงานใหม่',
                                  'Makluman Kerja Baharu',
                                ),
                                subtitle: AppStrings.t(
                                  'Pop-up & notification when a new job arrives',
                                  'แจ้งเตือนนอกแอปและป๊อปอัปเมื่อมีงานใหม่เข้า',
                                  'Pop-up & notifikasi apabila kerja baharu tiba',
                                ),
                                trailing: Switch.adaptive(
                                  key: const Key('settings-job-alerts-switch'),
                                  value: AppPreferencesService.jobAlertsEnabled,
                                  activeThumbColor: AppColors.secondary,
                                  onChanged:
                                      AppPreferencesService.setJobAlertsEnabled,
                                ),
                              ),
                            ],
                            Divider(height: 1, color: AppColors.cardBorder),
                            _settingsItem(
                              icon: Icons.donut_large_rounded,
                              title: AppStrings.t(
                                'Storage & Cache',
                                'พื้นที่จัดเก็บและแคช',
                                'Storan & Cache',
                              ),
                              subtitle: AppStrings.t(
                                'View and clear cached data',
                                'ดูและล้างข้อมูลแคช',
                                'Lihat pecahan cache & kosongkan ruang',
                              ),
                              trailing: Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textSecondary,
                                size: 22,
                              ),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const StorageCacheScreen(),
                                  ),
                                );
                              },
                            ),
                          ]),
                        ),
                      const SizedBox(height: AppSpacing.lg),

                      if (_canViewTechHistory) ...[
                        // TECHNICIAN & ADMIN — Job & Report History
                        FadeSlideEntry(
                          yOffset: 15,
                          child: _sectionLabel(
                            AppStrings.t('TECHNICIAN', 'งานช่าง', 'JURUTEKNIK'),
                          ),
                        ),
                        FadeSlideEntry(
                          yOffset: 16,
                          child: _groupCard([
                            if (_isLeadTechnician) ...[
                              KeyedSubtree(
                                key: const Key('settings-lead-monitor-tile'),
                                child: _settingsItem(
                                  icon: Icons.radar_rounded,
                                  title: AppStrings.t(
                                    'Team Monitor (Lead)',
                                    'ติดตามงานทีมช่าง (Lead)',
                                    'Pantauan Pasukan (Lead)',
                                  ),
                                  subtitle: AppStrings.t(
                                    'Live crew status, % progress & team reports',
                                    'ดูสถานะทีมสด ความคืบหน้า % และตรวจรายงาน',
                                    'Status kru, % kemajuan & laporan pasukan',
                                  ),
                                  trailing: Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppColors.textSecondary,
                                    size: 22,
                                  ),
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            const LeadTeamMonitorScreen(),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              Divider(height: 1, color: AppColors.cardBorder),
                            ],
                            _settingsItem(
                              icon: Icons.assignment_turned_in_outlined,
                              title: AppStrings.t(
                                'Job & Report History',
                                'ประวัติงานและรายงาน',
                                'Sejarah Kerja & Laporan',
                              ),
                              subtitle: AppStrings.t(
                                'View completed jobs and submitted reports',
                                'ดูงานที่ทำและรายงานที่ส่งแล้ว',
                                'Kerja selesai, sesi & laporan kerja dihantar',
                              ),
                              trailing: ValueListenableBuilder<int>(
                                valueListenable: TechnicianService.returnedReportCount,
                                builder: (_, count, _) => Badge(
                                  key: const Key('settings-revision-badge'),
                                  isLabelVisible: count > 0,
                                  backgroundColor: AppColors.error,
                                  child: Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary, size: 22),
                                ),
                              ),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        const TechnicianHistoryScreen(),
                                  ),
                                );
                              },
                            ),
                            Divider(height: 1, color: AppColors.cardBorder),
                            KeyedSubtree(
                              key: const Key('settings-tech-manual-tile'),
                              child: _settingsItem(
                                icon: Icons.menu_book_rounded,
                                title: AppStrings.t(
                                  'Technician Manual',
                                  'คู่มือการใช้งานช่าง',
                                  'Manual Juruteknik',
                                ),
                                subtitle: AppStrings.t(
                                  'Illustrated step-by-step guide & PDF export',
                                  'คู่มือพร้อมภาพจริง 26 ภาพ และดาวน์โหลด PDF',
                                  'Panduan bergambar langkah demi langkah & PDF',
                                ),
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppColors.textSecondary,
                                  size: 22,
                                ),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const TechnicianManualScreen(),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ]),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],

                      if (_canManagePayroll || _canApproveLeave) ...[
                        // MANAGEMENT (HR / Admin / Accountant / Manager / Owner)
                        FadeSlideEntry(
                          yOffset: 15,
                          child: _sectionLabel(
                            AppStrings.t('MANAGEMENT', 'การจัดการ'),
                          ),
                        ),
                        FadeSlideEntry(
                          yOffset: 16,
                          child: _groupCard([
                            if (_canApproveLeave) ...[
                              KeyedSubtree(
                                key: const Key('settings-leave-approval-tile'),
                                child: _settingsItem(
                                  icon: Icons.fact_check_outlined,
                                  title: AppStrings.t(
                                    'Leave Approvals',
                                    'อนุมัติใบลาพนักงาน',
                                    'Kelulusan Cuti',
                                  ),
                                  subtitle: AppStrings.t(
                                    'Review, approve or reject employee leave requests',
                                    'ตรวจสอบ อนุมัติ หรือปฏิเสธคำขอลาของพนักงาน',
                                    'Semak, lulus atau tolak permohonan cuti pekerja',
                                  ),
                                  trailing: Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppColors.textSecondary,
                                    size: 22,
                                  ),
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            const LeaveApprovalScreen(),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              if (_canManagePayroll)
                                Divider(height: 1, color: AppColors.cardBorder),
                            ],
                            if (_canManagePayroll)
                              _settingsItem(
                                icon: Icons.account_balance_wallet_outlined,
                                title: AppStrings.t(
                                  'Payroll & Deductions',
                                  'จัดการค่าแรงและรายการหัก',
                                ),
                                subtitle: AppStrings.t(
                                  'Hourly rate, Accommodation, Social Security, Work Insurance',
                                  'เรทต่อชั่วโมง · ค่าที่พัก · ประกันสังคม · ค่าประกันงาน',
                                ),
                                trailing: Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppColors.textSecondary,
                                  size: 22,
                                ),
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          const PayrollManagementScreen(),
                                    ),
                                  );
                                },
                              ),
                          ]),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],

                      // ABOUT
                      FadeSlideEntry(
                        yOffset: 16,
                        child: _sectionLabel(
                          AppStrings.t('ABOUT', 'เกี่ยวกับแอป'),
                        ),
                      ),
                      FadeSlideEntry(
                        yOffset: 18,
                        child: _groupCard([
                          KeyedSubtree(
                            key: const Key('settings-help-faq-tile'),
                            child: _settingsItem(
                              icon: Icons.help_outline_rounded,
                              title: AppStrings.t(
                                'Help & FAQ',
                                'คู่มือและคำถามที่พบบ่อย',
                                'Bantuan & Soalan Lazim',
                              ),
                              subtitle: AppStrings.t(
                                'Quick guide & common questions',
                                'วิธีใช้งานแอปและคำถามที่พบบ่อย',
                                'Panduan ringkas & soalan lazim',
                              ),
                              trailing: Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textSecondary,
                                size: 22,
                              ),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const HelpFaqScreen(),
                                  ),
                                );
                              },
                            ),
                          ),
                          Divider(height: 1, color: AppColors.cardBorder),
                          KeyedSubtree(
                            key: const Key('settings-check-update-tile'),
                            child: _settingsItem(
                              icon: Icons.system_update_rounded,
                              title: AppStrings.t(
                                'Check for Updates',
                                'ตรวจสอบอัปเดต',
                                'Semak Kemas Kini',
                              ),
                              subtitle: AppStrings.t(
                                'Download latest version from portal',
                                'ดาวน์โหลดเวอร์ชันล่าสุดจากพอร์ทัล',
                                'Muat turun versi terkini dari portal',
                              ),
                              onTap: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                final info =
                                    await AppUpdateService.checkForUpdate(
                                  force: true,
                                );
                                if (!context.mounted) return;
                                if (info != null) {
                                  await AppUpdateDialog.show(context, info);
                                } else {
                                  messenger
                                    ..clearSnackBars()
                                    ..showSnackBar(
                                      SnackBar(
                                        behavior: SnackBarBehavior.floating,
                                        content: Text(
                                          AppStrings.t(
                                            'You are on the latest version.',
                                            'คุณใช้งานเวอร์ชันล่าสุดแล้ว',
                                            'Anda menggunakan versi terkini.',
                                          ),
                                        ),
                                      ),
                                    );
                                }
                              },
                            ),
                          ),
                          Divider(height: 1, color: AppColors.cardBorder),
                          KeyedSubtree(
                            key: const Key('settings-changelog-tile'),
                            child: _settingsItem(
                              icon: Icons.new_releases_outlined,
                              title: AppStrings.t(
                                "What's New",
                                'ประวัติการอัปเดต',
                                'Log Perubahan',
                              ),
                              subtitle: AppStrings.t(
                                'View app changelog & recent updates',
                                'ดูรายการเปลี่ยนแปลงและการอัปเดตล่าสุด',
                                'Lihat log perubahan & kemas kini terkini',
                              ),
                              trailing: Icon(
                                Icons.chevron_right_rounded,
                                color: AppColors.textSecondary,
                                size: 22,
                              ),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const ChangelogScreen(),
                                  ),
                                );
                              },
                            ),
                          ),
                          Divider(height: 1, color: AppColors.cardBorder),
                          _settingsItem(
                            icon: Icons.info_outline_rounded,
                            title: 'Cirrus EMS',
                            onTap: _tapVersion,
                            subtitle: AppStrings.t(
                              'Version 1.0.2 (Build ${AppUpdateService.currentBuildCode})',
                              'เวอร์ชัน 1.0.2 (Build ${AppUpdateService.currentBuildCode})',
                              'Versi 1.0.2 (Build ${AppUpdateService.currentBuildCode})',
                            ),
                          ),
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
