import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../database/app_database.dart';
import '../domain/expiry_alerts.dart';
import 'inventory_tools_screens.dart';

typedef ExpiryStock = ({DbExpiryBatch batch, DbProduct product});

final expiryStockProvider = StreamProvider.autoDispose<List<ExpiryStock>>(
  (ref) => ref.watch(databaseProvider).inventoryDao.watchExpiryStock(),
);

final expiryReminderProvider = FutureProvider.autoDispose<void>((ref) async {
  final prefs = ref.watch(settingsProvider);
  final service = ref.watch(notificationServiceProvider);
  final batches = ref.watch(expiryStockProvider);
  if (prefs.expiryAlertsEnabled && !batches.hasValue) return;

  final reminders = prefs.expiryAlertsEnabled
      ? planExpiryReminders(
          batches.requireValue
              .where((item) => item.batch.baseQuantity > Dec.zero)
              .map((item) => item.batch.expiresOn),
          DateTime.now(),
        )
      : <ExpiryReminder>[];
  await service.syncExpiryReminders(reminders, AppStrings(prefs.locale));
});

class ExpiryBanner extends ConsumerWidget {
  const ExpiryBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final batches = ref.watch(expiryStockProvider).valueOrNull;
    if (batches == null) return const SizedBox.shrink();

    final today = DateTime.now();
    var urgent = 0;
    var later = 0;
    var expired = 0;
    for (final item in batches) {
      if (item.batch.baseQuantity <= Dec.zero) continue;
      final days = expiryDaysLeft(item.batch.expiresOn, today);
      if (days < 0) {
        expired++;
      } else if (days <= 7) {
        urgent++;
      } else if (days <= 30) {
        later++;
      }
    }
    if (urgent + later + expired == 0) return const SizedBox.shrink();

    return AppBanner(
      icon: Icons.event_busy_outlined,
      tone: expired > 0 ? AppTone.danger : AppTone.warning,
      title: s.expiringStock,
      subtitle: [
        if (expired > 0) s.expiredBatches(expired),
        if (urgent > 0) s.expiryWindow(urgent, 7),
        if (later > 0) s.expiryWindow(later, 30),
      ].join(' · '),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const ExpiryScreen()),
      ),
    );
  }
}
