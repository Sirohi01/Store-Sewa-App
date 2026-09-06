import 'package:decimal/decimal.dart';

import '../../../core/utils/decimal_x.dart';
import '../../calculator/domain/units.dart';

enum PaymentMethod { cash, upi, khata, other }

enum GstMode { none, exclusive, inclusive }

/// One line in the cart.
///
/// [baseQuantity] is the authoritative amount in g / ml / pc / mm. The display
/// quantity and unit exist only for showing the row; inventory and totals use
/// the base value so a ₹20 loose sale deducts 285.714286 g, not 286 g.
class BillLine {
  const BillLine({
    required this.productId,
    required this.name,
    required this.baseQuantity,
    required this.displayUnit,
    required this.pricePerBase,
    this.lineDiscount,
    this.overriddenTotal,
  });

  final String productId;
  final String name;
  final Decimal baseQuantity;
  final MeasurementUnit displayUnit;
  final Decimal pricePerBase;
  final Decimal? lineDiscount;

  /// Set when the shopkeeper types a final figure for the row (the common
  /// "₹20 ki cheeni" case). Keeps the customer-facing number exact instead of
  /// letting rounding drift by a paisa.
  final Decimal? overriddenTotal;

  Decimal get displayQuantity => Dec.div(baseQuantity, displayUnit.factor);

  Decimal get grossTotal =>
      overriddenTotal ?? Dec.money(baseQuantity * pricePerBase);

  Decimal get netTotal =>
      Dec.money(grossTotal - (lineDiscount ?? Decimal.zero));

  BillLine copyWith({Decimal? baseQuantity, Decimal? lineDiscount}) => BillLine(
        productId: productId,
        name: name,
        baseQuantity: baseQuantity ?? this.baseQuantity,
        displayUnit: displayUnit,
        pricePerBase: pricePerBase,
        lineDiscount: lineDiscount ?? this.lineDiscount,
        overriddenTotal: baseQuantity == null ? overriddenTotal : null,
      );
}

class BillTotals {
  const BillTotals({
    required this.subtotal,
    required this.discount,
    required this.taxableValue,
    required this.gst,
    required this.total,
    required this.itemCount,
  });

  final Decimal subtotal;
  final Decimal discount;
  final Decimal taxableValue;
  final Decimal gst;
  final Decimal total;
  final int itemCount;
}

class BillingService {
  const BillingService();

  /// GST is off by default. When inclusive, the printed total is unchanged and
  /// the tax component is merely extracted for the receipt.
  BillTotals totals({
    required List<BillLine> lines,
    Decimal? billDiscount,
    GstMode gstMode = GstMode.none,
    Decimal? gstPercent,
  }) {
    var subtotal = Decimal.zero;
    var lineDiscounts = Decimal.zero;

    for (final l in lines) {
      subtotal += l.grossTotal;
      lineDiscounts += l.lineDiscount ?? Decimal.zero;
    }

    final discount = lineDiscounts + (billDiscount ?? Decimal.zero);
    final afterDiscount = subtotal - discount;

    if (gstMode == GstMode.none ||
        gstPercent == null ||
        gstPercent == Decimal.zero) {
      return BillTotals(
        subtotal: Dec.money(subtotal),
        discount: Dec.money(discount),
        taxableValue: Dec.money(afterDiscount),
        gst: Decimal.zero,
        total: Dec.money(afterDiscount),
        itemCount: lines.length,
      );
    }

    final rate = Dec.div(gstPercent, Dec.hundred);

    if (gstMode == GstMode.exclusive) {
      final gst = Dec.money(afterDiscount * rate);
      return BillTotals(
        subtotal: Dec.money(subtotal),
        discount: Dec.money(discount),
        taxableValue: Dec.money(afterDiscount),
        gst: gst,
        total: Dec.money(afterDiscount + gst),
        itemCount: lines.length,
      );
    }

    final taxable = Dec.div(afterDiscount, Dec.one + rate);
    return BillTotals(
      subtotal: Dec.money(subtotal),
      discount: Dec.money(discount),
      taxableValue: Dec.money(taxable),
      gst: Dec.money(afterDiscount - taxable),
      total: Dec.money(afterDiscount),
      itemCount: lines.length,
    );
  }

  /// Bill numbers are generated locally and must stay unique per day without a
  /// server. Format: yyyyMMdd-NNNN, where NNNN is the day's sequence.
  String nextBillNumber(DateTime date, int sequenceForDay) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y$m$d-${sequenceForDay.toString().padLeft(4, '0')}';
  }
}
