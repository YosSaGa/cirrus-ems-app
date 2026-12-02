import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../screens/notifications_screen.dart';
import '../services/notification_history_store.dart';
import '../theme/app_theme.dart';

/// Consistent AppBar bell icon with a live unread badge that opens
/// [NotificationsScreen].
class NotificationBellButton extends StatelessWidget {
  const NotificationBellButton({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: NotificationHistoryStore.unreadCountNotifier,
      builder: (context, unread, _) {
        return IconButton(
          key: const Key('notification-bell-button'),
          tooltip: AppStrings.t(
            'Notifications',
            'ประวัติการแจ้งเตือน',
            'Notifikasi',
          ),
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            );
          },
          icon: Badge(
            isLabelVisible: unread > 0,
            label: Text(unread > 99 ? '99+' : '$unread'),
            backgroundColor: AppColors.error,
            textColor: Colors.white,
            child: const Icon(Icons.notifications_none_rounded),
          ),
        );
      },
    );
  }
}
