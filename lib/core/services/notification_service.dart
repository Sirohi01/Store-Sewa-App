import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Thin wrapper over flutter_local_notifications for the app's three
/// on-device reminder types. Everything here fires immediately (`.show`) —
/// there is no exact-alarm scheduling, so it needs no background isolate and
/// stays fully offline and free.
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
