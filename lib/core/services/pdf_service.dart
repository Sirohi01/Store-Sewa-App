import 'dart:typed_data';

import 'package:barcode/barcode.dart' as bc;
import 'package:decimal/decimal.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../database/app_database.dart';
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
  }) async {
    final doc = pw.Document();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(20),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Center(
              child: pw.Text(
                shopName,
                style:
                    pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
              ),
            ),
            if (shopAddress != null && shopAddress.isNotEmpty)
              pw.Center(
                child: pw.Text(
                  shopAddress,
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ),
            if (shopPhone != null && shopPhone.isNotEmpty)
              pw.Center(
                child: pw.Text(
                  shopPhone,
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ),
            pw.SizedBox(height: 10),
            pw.Divider(),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  bill.billNumber,
                  style: const pw.TextStyle(fontSize: 10),
                ),
                pw.Text(
                  _formatDate(bill.createdAt),
                  style: const pw.TextStyle(fontSize: 10),
                ),
              ],
            ),
            pw.Divider(),
            pw.SizedBox(height: 6),
            pw.Table(
              columnWidths: const {
                0: pw.FlexColumnWidth(3),
                1: pw.FlexColumnWidth(1.2),
                2: pw.FlexColumnWidth(1.5),
              },
              children: [
                pw.TableRow(
                  children: [
                    pw.Text(
                      s.itemsLabel,
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Text(
                      s.quantity,
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Text(
                      s.total,
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
                for (final item in items)
                  pw.TableRow(
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 4),
                        child: pw.Text(
                          item.productName,
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 4),
                        child: pw.Text(
                          '${Dec.trim(item.baseQuantity)} ${item.displayUnitId}',
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 4),
                        child: pw.Text(
                          Dec.moneyString(item.lineTotal),
                          style: const pw.TextStyle(fontSize: 10),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            pw.SizedBox(height: 10),
            pw.Divider(),
            if (bill.discount > Decimal.zero)
              _totalsRow(s.discount, '-${Dec.moneyString(bill.discount)}'),
            if (bill.gst > Decimal.zero)
              _totalsRow('GST', Dec.moneyString(bill.gst)),
            _totalsRow(s.total, Dec.moneyString(bill.total), bold: true),
            if (bill.amountReceived != null)
              _totalsRow(s.cashReceived, Dec.moneyString(bill.amountReceived!)),
            if (bill.changeGiven != null)
              _totalsRow(s.returnAmount, Dec.moneyString(bill.changeGiven!)),
            pw.SizedBox(height: 16),
            pw.Center(
              child: pw.Text(s.tagline, style: const pw.TextStyle(fontSize: 8)),
            ),
          ],
        ),
      ),
    );

    return doc.save();
  }

  pw.Widget _totalsRow(String label, String value, {bool bold = false}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: bold ? 13 : 10,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
            pw.Text(
              '₹$value',
              style: pw.TextStyle(
                fontSize: bold ? 13 : 10,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              ),
            ),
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
