import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/services/pdf_service.dart';
import '../../../core/services/thermal_print_service.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../database/app_database.dart';
import '../../../core/providers/app_providers.dart';
import 'cart_controller.dart';
import 'held_and_returns_screen.dart';
import 'payment_screen.dart';

final billHistoryProvider = StreamProvider<List<DbBill>>(
  (ref) => ref.watch(billRepositoryProvider).watchBills(),
);

class BillHistoryScreen extends ConsumerWidget {
  const BillHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final bills = ref.watch(billHistoryProvider);

    return Scaffold(
      appBar: AppBar(title: Text(s.billHistoryTitle)),
      body: SafeArea(
        child: bills.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(
            child: Text(s.couldNotLoadBills),
          ),
          data: (list) {
            if (list.isEmpty) {
              return AppEmptyState(
                icon: Icons.receipt_long_outlined,
                title: s.noBills,
                hint: s.noBillsHint,
              );
            }

            // Grouped by day, because "when did I sell that" is how a
            // shopkeeper searches, not by bill number.
            final grouped = <String, List<DbBill>>{};
            for (final b in list) {
              grouped.putIfAbsent(_dayLabel(s, b.createdAt), () => []).add(b);
            }

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                for (final entry in grouped.entries) ...[
                  SectionHeader(
                    title: entry.key,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xs,
                      AppSpacing.lg,
                      0,
                      AppSpacing.sm,
                    ),
                    action: TonePill(
                      label: '₹${Dec.moneyString(
                        entry.value.fold(Dec.zero, (sum, b) => sum + b.total),
                      )}',
                    ),
                  ),
                  for (final bill in entry.value)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: AppCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        onTap: () => _showDetails(context, ref, bill),
                        child: Row(
                          children: [
                            const ToneIcon(
                              icon: Icons.receipt_long_outlined,
                              size: 18,
                              padding: AppSpacing.sm,
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    bill.billNumber,
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  Text(
                                    '${_time(bill.createdAt)}  ·  '
                                    '${s.paymentMethodLabel(bill.paymentMethod)}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '₹${Dec.moneyString(bill.total)}',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  String _dayLabel(AppStrings s, DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(day).inDays;

    return s.dayLabel(diff, '${day.day}/${day.month}/${day.year}');
  }

  String _time(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  Future<void> _showDetails(
    BuildContext context,
    WidgetRef ref,
    DbBill bill,
  ) async {
    final s = context.s;
    final items = await ref.read(billRepositoryProvider).itemsFor(bill.id);
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                bill.billNumber,
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.lg),
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Row(
                    children: [
                      Expanded(child: Text(item.productName)),
                      Text('₹${Dec.moneyString(item.lineTotal)}'),
                    ],
                  ),
                ),
              const Divider(height: AppSpacing.xl),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(s.total),
                  Text(
                    '₹${Dec.moneyString(bill.total)}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              if (bill.changeGiven != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  s.receivedChangeText(
                    Dec.moneyString(bill.amountReceived!),
                    Dec.moneyString(bill.changeGiven!),
                  ),
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: () => _printReceipt(ctx, ref, bill, items),
                icon: const Icon(Icons.print_outlined),
                label: Text(s.printOrShareReceipt),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _repeat(ctx, ref, items),
                      icon: const Icon(Icons.repeat),
                      label: Text(s.repeat),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: bill.total <= Decimal.zero
                          ? null
                          : () {
                              Navigator.pop(ctx);
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => ReturnScreen(bill: bill),
                                ),
                              );
                            },
                      icon: const Icon(Icons.undo),
                      label: Text(s.returnMovement),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _printReceipt(
    BuildContext ctx,
    WidgetRef ref,
    DbBill bill,
    List<DbBillItem> items,
  ) async {
    final s = ctx.s;
    final prefs = ref.read(preferencesProvider);
    final bytes = await const PdfService().buildBillReceipt(
      s: s,
      shopName: prefs.shopName ?? s.appName,
      shopPhone: prefs.shopPhone,
      shopAddress: prefs.shopAddress,
      bill: bill,
      items: items,
    );

    if (!ctx.mounted) return;
    final hasThermalPrinter = prefs.thermalPrinterMac != null;

    await showModalBottomSheet<void>(
      context: ctx,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetCtx);
                        Printing.layoutPdf(onLayout: (_) async => bytes);
                      },
                      icon: const Icon(Icons.print_outlined),
                      label: Text(s.printLabel),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetCtx);
                        Printing.sharePdf(
                          bytes: bytes,
                          filename: '${bill.billNumber}.pdf',
                        );
                      },
                      icon: const Icon(Icons.share_outlined),
                      label: Text(s.shareLabel),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetCtx);
                  if (hasThermalPrinter) {
                    _printViaBluetooth(ctx, ref, bill, items);
                  } else {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text(s.noPrinterSetUp)),
                    );
                  }
                },
                icon: const Icon(Icons.bluetooth),
                label: Text(s.printViaBluetooth),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _printViaBluetooth(
    BuildContext ctx,
    WidgetRef ref,
    DbBill bill,
    List<DbBillItem> items,
  ) async {
    final s = ctx.s;
    final prefs = ref.read(preferencesProvider);
    final mac = prefs.thermalPrinterMac;
    if (mac == null) return;

    const printer = ThermalPrintService();
    final granted = await printer.requestPermissions();
    if (!granted) {
      if (!ctx.mounted) return;
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(content: Text(s.bluetoothPermissionNeeded)),
      );
      return;
    }

    if (!ctx.mounted) return;
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(content: Text(s.connectingToPrinter)),
    );

    var ok = await printer.isConnected;
    if (!ok) ok = await printer.connect(mac);

    if (ok) {
      ok = await printer.printReceipt(
        s: s,
        shopName: prefs.shopName ?? s.appName,
        shopPhone: prefs.shopPhone,
        shopAddress: prefs.shopAddress,
        bill: bill,
        items: items,
      );
    }

    if (!ctx.mounted) return;
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(
        content: Text(ok ? s.printedSuccessfully : s.printerPrintFailed),
      ),
    );
  }

  /// Loads the same items into a fresh cart at today's prices.
  Future<void> _repeat(
    BuildContext ctx,
    WidgetRef ref,
    List<DbBillItem> items,
  ) async {
    await ref.read(cartControllerProvider.notifier).loadRepeat(
      [
        for (final i in items)
          (
            productId: i.productId,
            name: i.productName,
            baseQuantity: i.baseQuantity,
            unitId: i.displayUnitId,
          ),
      ],
      ref.read(productRepositoryProvider).findById,
    );

    if (!ctx.mounted) return;
    Navigator.pop(ctx);
    ScaffoldMessenger.of(ctx).showSnackBar(
      SnackBar(content: Text(ctx.s.itemsLoadedIntoBill)),
    );
  }
}
