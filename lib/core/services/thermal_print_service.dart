import 'package:decimal/decimal.dart';
import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../database/app_database.dart';
import '../localization/app_strings.dart';
import '../utils/decimal_x.dart';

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
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm58, profile);
    final bytes = <int>[];

    bytes.addAll(
      generator.text(
        shopName,
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size2,
        ),
      ),
    );
    if (shopAddress != null && shopAddress.isNotEmpty) {
      bytes.addAll(
        generator.text(
          shopAddress,
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }
    if (shopPhone != null && shopPhone.isNotEmpty) {
      bytes.addAll(
        generator.text(
          shopPhone,
          styles: const PosStyles(align: PosAlign.center),
        ),
      );
    }
    bytes.addAll(generator.hr());
    bytes.addAll(generator.text(bill.billNumber));
    bytes.addAll(generator.text(_formatDate(bill.createdAt)));
    bytes.addAll(generator.hr());

    for (final item in items) {
      bytes.addAll(
        generator.row([
          PosColumn(text: item.productName, width: 7),
          PosColumn(
            text: Dec.moneyString(item.lineTotal),
            width: 5,
            styles: const PosStyles(align: PosAlign.right),
          ),
        ]),
      );
      bytes.addAll(
        generator.text(
          '  ${Dec.trim(item.baseQuantity)} ${item.displayUnitId}',
          styles: const PosStyles(
            height: PosTextSize.size1,
            width: PosTextSize.size1,
          ),
        ),
      );
    }

    bytes.addAll(generator.hr());
    if (bill.discount > Decimal.zero) {
      bytes.addAll(
        _totalsRow(generator, s.discount, '-${Dec.moneyString(bill.discount)}'),
      );
    }
    if (bill.gst > Decimal.zero) {
      bytes.addAll(_totalsRow(generator, 'GST', Dec.moneyString(bill.gst)));
    }
    bytes.addAll(
      _totalsRow(generator, s.total, Dec.moneyString(bill.total), bold: true),
    );
    if (bill.amountReceived != null) {
      bytes.addAll(
        _totalsRow(
          generator,
          s.cashReceived,
          Dec.moneyString(bill.amountReceived!),
        ),
      );
    }
    if (bill.changeGiven != null) {
      bytes.addAll(
        _totalsRow(
          generator,
          s.returnAmount,
          Dec.moneyString(bill.changeGiven!),
        ),
      );
    }

    bytes.addAll(generator.feed(1));
    bytes.addAll(
      generator.text(
        s.tagline,
        styles: const PosStyles(align: PosAlign.center),
      ),
    );
    bytes.addAll(generator.feed(2));
    bytes.addAll(generator.cut());

    return PrintBluetoothThermal.writeBytes(bytes)
        .timeout(_timeout, onTimeout: () => false);
  }

  List<int> _totalsRow(
    Generator g,
    String label,
    String value, {
    bool bold = false,
  }) =>
      g.row([
        PosColumn(text: label, width: 7, styles: PosStyles(bold: bold)),
        PosColumn(
          text: '₹$value',
          width: 5,
          styles: PosStyles(bold: bold, align: PosAlign.right),
        ),
      ]);

  String _formatDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}'
      '  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
}
