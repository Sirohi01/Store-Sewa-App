import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/providers/app_providers.dart';
import '../core/services/notification_service.dart';
import '../core/services/preferences_service.dart';
import '../database/app_database.dart';
import '../features/billing/data/bill_repository.dart';
import '../features/billing/presentation/payment_screen.dart';
import '../features/khata/data/khata_repository.dart';
import '../features/khata/presentation/khata_screen.dart';
import '../features/purchases/data/purchase_repository.dart';
import '../features/purchases/presentation/purchases_screen.dart';
import '../features/calculator/domain/units.dart';
import 'app.dart';

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  final database = AppDatabase();
  final preferences = await PreferencesService.create();
  final notifications = NotificationService();
  await notifications.init();

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        preferencesProvider.overrideWithValue(preferences),
        notificationServiceProvider.overrideWithValue(notifications),
        billRepositoryProvider.overrideWithValue(LocalBillRepository(database)),
        khataRepositoryProvider
            .overrideWithValue(LocalKhataRepository(database)),
        purchaseRepositoryProvider.overrideWithValue(
          LocalPurchaseRepository(database, registry: UnitRegistry()),
        ),
      ],
      child: const PramodKiranaApp(),
    ),
  );
}
