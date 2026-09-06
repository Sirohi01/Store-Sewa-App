import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/inventory/domain/inventory_service.dart';
import '../../features/khata/presentation/khata_screen.dart';
import '../localization/app_strings.dart';
import '../utils/decimal_x.dart';
import 'app_providers.dart';

/// Runs the three daily reminder checks (low stock, khata dues, backup) at
/// most once a day each — throttled via a stored 'yyyy-MM-dd' key so opening
/// the app repeatedly doesn't spam notifications. Watched once from
/// [HomeScreen] so it fires shortly after the app is unlocked.
final reminderCheckProvider = FutureProvider.autoDispose<void>((ref) async {
  final prefs = ref.read(preferencesProvider);
  final notifications = ref.read(notificationServiceProvider);
  final s = AppStrings(ref.read(settingsProvider).locale);
  final today = _todayKey();

  if (prefs.lowStockAlertsEnabled && prefs.lastLowStockNotifiedDate != today) {
    final products =
        await ref.read(productRepositoryProvider).watchActive().first;
    const inventory = InventoryService();
    final lowCount = products.where((p) {
      if (!p.trackStock) return false;
      return inventory.isLowStock(
        currentBaseQuantity: p.currentBaseStock ?? Decimal.zero,
        minimumBaseQuantity: p.minimumBaseStock,
      );
    }).length;

    if (lowCount > 0) {
      await notifications.showLowStock(
        s.lowStockNotifTitle,
        s.lowStockNotifBody(lowCount),
      );
    }
    await prefs.setLastLowStockNotifiedDate(today);
  }

  if (prefs.khataReminderEnabled && prefs.lastKhataNotifiedDate != today) {
    final balances =
        await ref.read(khataRepositoryProvider).customersWithBalances();
    final owing = balances.where((c) => c.owes).toList();

    if (owing.isNotEmpty) {
      final total = owing.fold(Decimal.zero, (sum, c) => sum + c.balance);
      await notifications.showKhataDue(
        s.khataNotifTitle,
        s.khataNotifBody(owing.length, Dec.moneyString(total)),
      );
    }
    await prefs.setLastKhataNotifiedDate(today);
  }

  if (prefs.backupReminderEnabled &&
      prefs.lastBackupReminderNotifiedDate != today) {
    final last = prefs.lastBackupAt;
    final stale = last == null || DateTime.now().difference(last).inDays >= 7;

    if (stale) {
      await notifications.showBackupReminder(
        s.backupNotifTitle,
        s.backupNotifBody,
      );
    }
    await prefs.setLastBackupReminderNotifiedDate(today);
  }
});

String _todayKey() {
  final now = DateTime.now();
  return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
}
