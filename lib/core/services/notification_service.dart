import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../features/inventory/domain/expiry_alerts.dart';
import '../localization/app_strings.dart';

/// On-device notifications and expiry reminders.
class NotificationService {
  NotificationService() : _plugin = FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  static const _lowStockId = 1001;
  static const _khataId = 1002;
  static const _backupId = 1003;

  Future<void> init() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);
    await _plugin.initialize(settings);

    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.requestNotificationsPermission();
  }

  Future<void> showLowStock(String title, String body) => _show(
        _lowStockId,
        title,
        body,
        channelId: 'stock_alerts',
        channelName: 'Low stock alerts',
      );

  Future<void> showKhataDue(String title, String body) => _show(
        _khataId,
        title,
        body,
        channelId: 'khata_reminders',
        channelName: 'Khata due reminders',
      );

  Future<void> showBackupReminder(String title, String body) => _show(
        _backupId,
        title,
        body,
        channelId: 'backup_reminders',
        channelName: 'Backup reminders',
      );

  Future<void> _expirySync = Future.value();

  Future<void> syncExpiryReminders(
      List<ExpiryReminder> reminders, AppStrings s) {
    final task = _expirySync.then((_) => _replaceExpiryReminders(reminders, s));
    _expirySync =
        task.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return task;
  }

  Future<void> _replaceExpiryReminders(
    List<ExpiryReminder> reminders,
    AppStrings s,
  ) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    const prefix = 'expiry:';
    final pending = {
      for (final entry in await _plugin.pendingNotificationRequests())
        if (entry.payload?.startsWith(prefix) ?? false) entry.id: entry,
    };

    // Reserve space under Android vendor limits and keep the soonest dates.
    final next = reminders.take(120);
    final ids = next.map((reminder) => reminder.id).toSet();
    for (final id in pending.keys) {
      if (!ids.contains(id)) await _plugin.cancel(id);
    }
    for (final reminder in next) {
      final title = s.expiryAlerts;
      final body = s.expiryNotification(reminder.count, reminder.days);
      final payload = '$prefix${reminder.at.millisecondsSinceEpoch}';
      final previous = pending[reminder.id];
      if (previous?.title == title &&
          previous?.body == body &&
          previous?.payload == payload) {
        continue;
      }
      if (!reminder.at.isAfter(DateTime.now())) continue;
      await _plugin.zonedSchedule(
        reminder.id,
        title,
        body,
        tz.TZDateTime.from(reminder.at, tz.UTC),
        const NotificationDetails(
          android: AndroidNotificationDetails('stock_expiry', 'Stock expiry'),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
    }
  }

  Future<void> _show(
    int id,
    String title,
    String body, {
    required String channelId,
    required String channelName,
  }) {
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      ),
    );
    return _plugin.show(id, title, body, details);
  }
}
