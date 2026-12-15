import 'package:decimal/decimal.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:image/image.dart' as img;
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../database/app_database.dart';
import '../../features/billing/data/bill_payment.dart';
import '../../features/billing/domain/billing_service.dart';
import '../../features/calculator/domain/units.dart';
import '../localization/app_strings.dart';
import '../utils/decimal_x.dart';
import 'pdf_service.dart' show receiptQuantity;
import 'receipt_text.dart';

/// Talks ESC/POS bytes straight to a paired Bluetooth receipt printer.
///
/// Separate from [PdfService]: that one produces an ordinary PDF for any
/// printer or for sharing, this one is for the small thermal roll printers
/// kirana shops actually use at the counter.
///
/// On Android 12+, every call below except [requestPermissions] itself hits
/// a bug in print_bluetooth_thermal: if BLUETOOTH_CONNECT isn't granted yet,
/// its native side hits a branch that never calls back to Dart at all — the
/// awaited Future just hangs forever, which is why every call here is both
/// preceded by [requestPermissions] at the UI layer and wrapped in a timeout
/// as a last-resort safety net.
class ThermalPrintService {
  const ThermalPrintService();

  static const _timeout = Duration(seconds: 10);

  /// Must be called — and awaited — before any other method on this class.
  /// Returns false if the user declines, in which case callers should stop
  /// rather than risk the native hang described above.
  Future<bool> requestPermissions() async {
    final statuses = await [
      ph.Permission.bluetoothConnect,
      ph.Permission.bluetoothScan,
    ].request();
    return statuses.values.every((s) => s.isGranted || s.isLimited);
  }

  Future<bool> get isBluetoothEnabled => PrintBluetoothThermal.bluetoothEnabled
      .timeout(_timeout, onTimeout: () => false);

  Future<List<BluetoothInfo>> get pairedDevices =>
      PrintBluetoothThermal.pairedBluetooths
          .timeout(_timeout, onTimeout: () => const []);

  Future<bool> get isConnected => PrintBluetoothThermal.connectionStatus
      .timeout(_timeout, onTimeout: () => false);

  Future<bool> connect(String macAddress) =>
      PrintBluetoothThermal.connect(macPrinterAddress: macAddress)
          .timeout(_timeout, onTimeout: () => false);

  Future<bool> disconnect() => PrintBluetoothThermal.disconnect
      .timeout(_timeout, onTimeout: () => false);

  Future<bool> printReceipt({
    required AppStrings s,
    required String shopName,
    String? shopPhone,
    String? shopAddress,
    required DbBill bill,
    required List<DbBillItem> items,
    UnitRegistry? units,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm58, profile);
    final bytes = <int>[];
    final registry = units ?? UnitRegistry();

    Future<void> text(String value,
        {bool center = false, bool bold = false}) async {
      final align = center ? PosAlign.center : PosAlign.left;
      if (!needsReceiptRaster(value)) {
        bytes.addAll(
            generator.text(value, styles: PosStyles(align: align, bold: bold)));
        return;
      }
      final raster = await rasterizeReceiptText(value,
          maxWidth: 382, fontSize: bold ? 25 : 20, bold: bold);
      bytes.addAll(
          generator.imageRaster(img.decodePng(raster.png)!, align: align));
    }

    Future<void> row(String label, String value, {bool bold = false}) async {
      if (!needsReceiptRaster(label) &&
          label.length <= 18 &&
          value.length <= 13) {
        bytes.addAll(generator.row([
          PosColumn(text: label, width: 7, styles: PosStyles(bold: bold)),
          PosColumn(
              text: value,
              width: 5,
              styles: PosStyles(bold: bold, align: PosAlign.right)),
        ]));
        return;
      }
      final right = await rasterizeReceiptText(value,
          maxWidth: 142, fontSize: 20, bold: bold);
      final left = await rasterizeReceiptText(label,
          maxWidth: 366 - right.width, fontSize: 20, bold: bold);
      final line = img.Image(
          width: 384,
          height:
              (left.height > right.height ? left.height : right.height).ceil());
      img.fill(line, color: img.ColorRgb8(255, 255, 255));
      img.compositeImage(line, img.decodePng(left.png)!, dstX: 2, dstY: 0);
      img.compositeImage(line, img.decodePng(right.png)!,
          dstX: 382 - right.width.ceil(), dstY: 0);
      bytes.addAll(generator.imageRaster(line));
    }

    await text(shopName, center: true, bold: true);
    if (shopAddress != null && shopAddress.isNotEmpty)
      await text(shopAddress, center: true);
    if (shopPhone != null && shopPhone.isNotEmpty)
      await text(shopPhone, center: true);
    bytes.addAll(generator.hr());
    await text(bill.billNumber);
    await text(_formatDate(bill.createdAt));
    bytes.addAll(generator.hr());

    for (final item in items) {
      await row(item.productName, Dec.moneyString(item.lineTotal));
      await text('  ${receiptQuantity(item, registry)}');
    }

    bytes.addAll(generator.hr());
    if (bill.discount != Decimal.zero)
      await row(s.discount, Dec.moneyString(-bill.discount));
    if (bill.gst != Decimal.zero) await row('GST', Dec.moneyString(bill.gst));
    await row(s.total, 'Rs ${Dec.moneyString(bill.total)}', bold: true);
    if (bill.method == PaymentMethod.split) {
      for (final (method, amount) in bill.payment.parts) {
        await row(s.paymentMethodLabel(method.name), Dec.moneyString(amount));
      }
    }
    if (bill.amountReceived != null)
      await row(s.cashReceived, Dec.moneyString(bill.amountReceived!));
    if (bill.changeGiven != null)
      await row(s.returnAmount, Dec.moneyString(bill.changeGiven!));

    bytes.addAll(generator.feed(1));
    await text(s.tagline, center: true);
    bytes.addAll(generator.feed(2));
    bytes.addAll(generator.cut());
    return PrintBluetoothThermal.writeBytes(bytes)
        .timeout(const Duration(seconds: 30), onTimeout: () => false);
  }

  String _formatDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}'
      '  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
}
