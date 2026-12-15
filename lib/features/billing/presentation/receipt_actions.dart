import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/pdf_service.dart';
import '../../../core/services/thermal_print_service.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../database/app_database.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../data/bill_payment.dart';
import '../domain/billing_service.dart';

class ReceiptActions extends ConsumerStatefulWidget {
  const ReceiptActions({super.key, required this.bill, required this.items});

  final DbBill bill;
  final List<DbBillItem> items;

  @override
  ConsumerState<ReceiptActions> createState() => _ReceiptActionsState();
}

class _ReceiptActionsState extends ConsumerState<ReceiptActions> {
  bool _busy = false;

  Future<void> _dispatch({bool share = false, bool bluetooth = false}) async {
    if (_busy) return;
    final s = context.s;
    final prefs = ref.read(preferencesProvider);
    final bill = widget.bill;
    final units = ref.read(unitRegistryProvider);
    final items = widget.items;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);

    void showMessage(String message) {
      if (mounted) messenger.showSnackBar(SnackBar(content: Text(message)));
    }

    try {
      if (bluetooth) {
        final mac = prefs.thermalPrinterMac;
        if (mac == null) return;
        const printer = ThermalPrintService();
        if (!await printer.requestPermissions()) {
          showMessage(s.bluetoothPermissionNeeded);
          return;
        }
        final connected =
            await printer.isConnected || await printer.connect(mac);
        final printed = connected &&
            await printer.printReceipt(
              s: s,
              shopName: prefs.shopName ?? s.appName,
              shopPhone: prefs.shopPhone,
              shopAddress: prefs.shopAddress,
              bill: bill,
              items: items,
              units: units,
            );
        showMessage(printed ? s.printedSuccessfully : s.printerPrintFailed);
        return;
      }

      final bytes = await const PdfService().buildBillReceipt(
        s: s,
        shopName: prefs.shopName ?? s.appName,
        shopPhone: prefs.shopPhone,
        shopAddress: prefs.shopAddress,
        bill: bill,
        items: items,
        units: units,
      );
      if (!mounted) return;
      if (share) {
        await Printing.sharePdf(
            bytes: bytes, filename: '${bill.billNumber}.pdf');
      } else {
        await Printing.layoutPdf(onLayout: (_) async => bytes);
      }
    } catch (_) {
      showMessage(bluetooth ? s.printerPrintFailed : s.receiptActionFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final hasPrinter = ref.watch(preferencesProvider).thermalPrinterMac != null;
    final bill = widget.bill;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (bill.method == PaymentMethod.split)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.xs,
              children: [
                for (final (method, amount) in bill.payment.parts)
                  Text(
                      '${s.paymentMethodLabel(method.name)}  ₹${Dec.moneyString(amount)}'),
              ],
            ),
          ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          alignment: WrapAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _dispatch(),
              icon: const Icon(Icons.print_outlined),
              label: Text(s.printLabel),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _dispatch(share: true),
              icon: const Icon(Icons.share_outlined),
              label: Text(s.shareLabel),
            ),
            if (hasPrinter)
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _dispatch(bluetooth: true),
                icon: const Icon(Icons.bluetooth),
                label: Text(s.printViaBluetooth),
              ),
          ],
        ),
        if (_busy)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.sm),
            child: LinearProgressIndicator(),
          ),
      ],
    );
  }
}

class CompletedBillScreen extends StatelessWidget {
  const CompletedBillScreen(
      {super.key, required this.bill, required this.items});

  final DbBill bill;
  final List<DbBillItem> items;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.saleCompleted)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            const SizedBox(height: AppSpacing.xl),
            Icon(Icons.check_circle_outline,
                size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: AppSpacing.md),
            Text(bill.billNumber,
                style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
            Text('₹${Dec.moneyString(bill.total)}',
                style: theme.textTheme.headlineLarge,
                textAlign: TextAlign.center),
            if (bill.amountReceived != null && bill.changeGiven != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                s.receivedChangeText(Dec.moneyString(bill.amountReceived!),
                    Dec.moneyString(bill.changeGiven!)),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            ReceiptActions(bill: bill, items: items),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.add_shopping_cart_outlined),
              label: Text(s.newBill),
            ),
          ],
        ),
      ),
    );
  }
}
