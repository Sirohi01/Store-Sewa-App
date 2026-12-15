import 'dart:typed_data';

import 'package:barcode/barcode.dart' as bc;
import 'package:decimal/decimal.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../database/app_database.dart';
import '../../features/billing/data/bill_payment.dart';
import '../../features/billing/domain/billing_service.dart';
import '../../features/calculator/domain/units.dart';
import 'receipt_text.dart';
import '../localization/app_strings.dart';
import '../utils/decimal_x.dart';

/// Builds the PDF documents the app can hand to the OS print/share sheet —
/// a bill receipt and a product barcode label.
///
/// Kept separate from [ThermalPrintService]: that one talks ESC/POS bytes
/// straight to a paired receipt printer, this one produces an ordinary PDF
/// for any printer, or just to share as a file.
class PdfService {
  const PdfService();

  Future<Uint8List> buildBillReceipt({
    required AppStrings s,
    required String shopName,
    String? shopPhone,
    String? shopAddress,
    required DbBill bill,
    required List<DbBillItem> items,
    UnitRegistry? units,
  }) async {
    final doc = pw.Document();
    final registry = units ?? UnitRegistry();
    final content = <pw.Widget>[
      pw.Center(
          child:
              await _receiptText(shopName, width: 370, size: 18, bold: true)),
      if (shopAddress != null && shopAddress.isNotEmpty)
        pw.Center(child: await _receiptText(shopAddress, width: 370, size: 9)),
      if (shopPhone != null && shopPhone.isNotEmpty)
        pw.Center(child: await _receiptText(shopPhone, width: 370, size: 9)),
      pw.SizedBox(height: 10),
      pw.Divider(),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(bill.billNumber),
          pw.Text(_formatDate(bill.createdAt))
        ],
      ),
      pw.Divider(),
      pw.Table(
        columnWidths: const {
          0: pw.FlexColumnWidth(3),
          1: pw.FlexColumnWidth(1.3),
          2: pw.FlexColumnWidth(1.4),
        },
        children: [
          pw.TableRow(
            repeat: true,
            children: [
              await _receiptText(s.itemsLabel, width: 190, bold: true),
              await _receiptText(s.quantity, width: 78, bold: true),
              await _receiptText(s.total, width: 88, bold: true),
            ],
          ),
          for (final item in items)
            pw.TableRow(children: [
              pw.Padding(
                padding: const pw.EdgeInsets.fromLTRB(0, 4, 5, 0),
                child: await _receiptText(item.productName, width: 190),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.fromLTRB(0, 4, 4, 0),
                child: await _receiptText(receiptQuantity(item, registry),
                    width: 78),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 4),
                child: pw.Text(Dec.moneyString(item.lineTotal),
                    style: const pw.TextStyle(fontSize: 10)),
              ),
            ]),
        ],
      ),
      pw.SizedBox(height: 10),
      pw.Divider(),
      if (bill.discount != Decimal.zero)
        await _totalsRow(s.discount, -bill.discount),
      if (bill.gst != Decimal.zero) await _totalsRow('GST', bill.gst),
      await _totalsRow(s.total, bill.total, bold: true),
      if (bill.method == PaymentMethod.split)
        for (final (method, amount) in bill.payment.parts)
          await _totalsRow(s.paymentMethodLabel(method.name), amount),
      if (bill.amountReceived != null)
        await _totalsRow(s.cashReceived, bill.amountReceived!),
      if (bill.changeGiven != null)
        await _totalsRow(s.returnAmount, bill.changeGiven!),
      pw.SizedBox(height: 12),
      pw.Center(child: await _receiptText(s.tagline, width: 370, size: 8)),
    ];
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(20),
      build: (_) => content,
    ));
    return doc.save();
  }

  Future<pw.Widget> _receiptText(
    String text, {
    required double width,
    double size = 10,
    bool bold = false,
  }) async {
    if (!needsReceiptRaster(text)) {
      return pw.Text(text,
          style: pw.TextStyle(
            fontSize: size,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          ));
    }
    final raster = await rasterizeReceiptText(
      text,
      maxWidth: width,
      fontSize: size,
      bold: bold,
      scale: 3,
    );
    return pw.Image(pw.MemoryImage(raster.png),
        width: raster.width, height: raster.height);
  }

  Future<pw.Widget> _totalsRow(String label, Decimal value,
          {bool bold = false}) async =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            await _receiptText(label,
                width: 230, size: bold ? 13 : 10, bold: bold),
            await _receiptText('₹${Dec.moneyString(value)}',
                width: 125, size: bold ? 13 : 10, bold: bold),
          ],
        ),
      );

  /// A small sticker-sized label: barcode, product name, price. Sized for a
  /// common shelf-label printer, not a full page.
  Future<Uint8List> buildBarcodeLabel({
    required String code,
    required String productName,
    required String price,
  }) async {
    final doc = pw.Document();
    const format = PdfPageFormat(
      50 * PdfPageFormat.mm,
      30 * PdfPageFormat.mm,
      marginAll: 4 * PdfPageFormat.mm,
    );

    doc.addPage(
      pw.Page(
        pageFormat: format,
        build: (context) => pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.center,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              productName,
              maxLines: 1,
              overflow: pw.TextOverflow.clip,
              style: const pw.TextStyle(fontSize: 9),
            ),
            pw.SizedBox(height: 2),
            pw.BarcodeWidget(
              barcode: bc.Barcode.code128(),
              data: code,
              width: format.availableWidth,
              height: 14 * PdfPageFormat.mm,
              drawText: true,
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              '₹$price',
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  String _formatDate(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}'
      '  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
}

String receiptQuantity(DbBillItem item, UnitRegistry registry) {
  final unit = registry.lookup(item.displayUnitId);
  if (unit == null) return Dec.trim(item.baseQuantity);
  return '${Dec.trim(Dec.div(item.baseQuantity, unit.factor))} ${unit.code}';
}
