import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/auth_service.dart';
import '../services/notification_history_store.dart';
import '../theme/app_theme.dart';
import '../widgets/marine_motion_loaders.dart';
import 'technician_history_screen.dart';

/// Displays recent in-app notifications (new jobs, returned reports, break
/// auto-resume, leave updates) with timestamp and read/unread state.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _userId = '';
  List<AppNotificationItem> _items = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = await AuthService.getSavedUser();
    final uid = user?['id']?.toString().trim() ?? '';
    final items = uid.isEmpty
        ? const <AppNotificationItem>[]
        : await NotificationHistoryStore.load(uid);
    NotificationHistoryStore.unreadCountNotifier.value = items
        .where((e) => !e.read)
        .length;
    if (!mounted) return;
    setState(() {
      _userId = uid;
      _items = items;
      _loading = false;
    });
  }

  Future<void> _markAllRead() async {
    if (_userId.isEmpty) return;
    await NotificationHistoryStore.markAllRead(_userId);
    await _load();
  }

  Future<void> _clearAll() async {
    if (_userId.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        key: const Key('notifications-clear-confirm-dialog'),
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.surface),
        ),
        title: Text(
          AppStrings.t(
            'Clear all notifications?',
            'ล้างการแจ้งเตือนทั้งหมด?',
            'Padam semua notifikasi?',
          ),
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.neutral,
          ),
        ),
        content: Text(
          AppStrings.t(
            'All notification history on this device will be removed.',
            'ประวัติการแจ้งเตือนทั้งหมดบนเครื่องนี้จะถูกลบออก',
            'Semua sejarah notifikasi pada peranti ini akan dipadamkan.',
          ),
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(AppStrings.t('Cancel', 'ยกเลิก', 'Batal')),
          ),
          FilledButton(
            key: const Key('notifications-clear-confirm-button'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(AppStrings.t('Clear', 'ล้างทั้งหมด', 'Kosongkan')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await NotificationHistoryStore.clear(_userId);
    await _load();
  }

  Future<void> _tapItem(AppNotificationItem item) async {
    if (_userId.isNotEmpty && !item.read) {
      await NotificationHistoryStore.markRead(_userId, item.id);
      await _load();
    }
    if (!mounted) return;
    if (item.type == 'revision' && (item.reportId ?? '').isNotEmpty) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              TechnicianHistoryScreen(revisionReportId: item.reportId),
        ),
      );
      if (mounted) await _load();
    }
  }

  String _formatBkk(String iso) {
    final dt = DateTime.tryParse(iso)?.toUtc().add(const Duration(hours: 7));
    if (dt == null) return '';
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    return '$hh:$mm · $dd/$mo';
  }

  (IconData, Color, Color) _styleForType(String type) {
    switch (type) {
      case 'revision':
        return (
          Icons.assignment_late_outlined,
          AppColors.warning,
          AppColors.warningContainer,
        );
      case 'break':
        return (
          Icons.free_breakfast_outlined,
          AppColors.neutral,
          AppColors.primary,
        );
      case 'leave':
        return (
          Icons.event_available_rounded,
          AppColors.success,
          AppColors.successContainer,
        );
      case 'new_job':
      default:
        return (
          Icons.build_circle_outlined,
          AppColors.secondary,
          AppColors.secondary.withValues(alpha: 0.14),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = _items.any((e) => !e.read);
    return Scaffold(
      backgroundColor: AppColors.primary,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        title: Text(
          AppStrings.t(
            'Notifications',
            'ประวัติการแจ้งเตือน',
            'Sejarah Notifikasi',
          ),
          style: TextStyle(
            color: AppColors.neutral,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          if (hasUnread)
            TextButton(
              key: const Key('notifications-mark-all-read'),
              onPressed: _markAllRead,
              child: Text(
                AppStrings.t('Read all', 'อ่านทั้งหมด', 'Baca semua'),
                style: TextStyle(
                  color: AppColors.neutral,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          if (_items.isNotEmpty)
            IconButton(
              key: const Key('notifications-clear-all'),
              tooltip: AppStrings.t('Clear', 'ล้างทั้งหมด', 'Kosongkan'),
              onPressed: _clearAll,
              icon: Icon(Icons.delete_sweep_outlined, color: AppColors.neutral),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: MarinePortholeLoader(size: 64))
          : _items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.notifications_off_outlined,
                      size: 46,
                      color: AppColors.textSecondary.withValues(alpha: 0.55),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppStrings.t(
                        'No notifications yet',
                        'ยังไม่มีประวัติการแจ้งเตือน',
                        'Tiada notifikasi lagi',
                      ),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.neutral,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppStrings.t(
                        'New jobs, returned reports, and break reminders will appear here.',
                        'งานใหม่ รายงานตีกลับ และการแจ้งเตือนเบรกจะแสดงที่นี่',
                        'Kerja baharu, laporan semakan dan peringatan rehat akan dipaparkan di sini.',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: _items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = _items[index];
                final (icon, fg, bg) = _styleForType(item.type);
                final timeStr = _formatBkk(item.timestampIso);
                return Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.surface),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.surface),
                    onTap: () => _tapItem(item),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.surface),
                        border: Border.all(
                          color: item.read
                              ? AppColors.cardBorder
                              : AppColors.secondary.withValues(alpha: 0.65),
                          width: item.read ? 1.0 : 1.4,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(icon, size: 20, color: fg),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: item.read
                                              ? FontWeight.w600
                                              : FontWeight.w800,
                                          color: AppColors.neutral,
                                        ),
                                      ),
                                    ),
                                    if (!item.read) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: AppColors.error,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  item.subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                    height: 1.35,
                                  ),
                                ),
                                if (timeStr.isNotEmpty) ...[
                                  const SizedBox(height: 5),
                                  Text(
                                    timeStr,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (item.type == 'revision' &&
                              (item.reportId ?? '').isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: AppColors.textSecondary,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
