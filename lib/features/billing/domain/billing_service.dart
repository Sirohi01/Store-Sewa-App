import 'package:decimal/decimal.dart';

import '../../../core/utils/decimal_x.dart';
import '../../calculator/domain/units.dart';

enum PaymentMethod { cash, upi, khata, other, split }

class PaymentAllocation {
  PaymentAllocation({Decimal? cash, Decimal? upi, Decimal? khata})
      : cash = cash ?? Decimal.zero,
        upi = upi ?? Decimal.zero,
        khata = khata ?? Decimal.zero;

  factory PaymentAllocation.single(PaymentMethod method, Decimal total) =>
      PaymentAllocation(
        cash: method == PaymentMethod.cash ? total : null,
        upi: method == PaymentMethod.upi ? total : null,
        khata: method == PaymentMethod.khata ? total : null,
      );

  final Decimal cash;
  final Decimal upi;
  final Decimal khata;

  Decimal get total => cash + upi + khata;

  Iterable<(PaymentMethod, Decimal)> get parts sync* {
    if (cash != Decimal.zero) yield (PaymentMethod.cash, cash);
    if (upi != Decimal.zero) yield (PaymentMethod.upi, upi);
    if (khata != Decimal.zero) yield (PaymentMethod.khata, khata);
  }

  bool isValidSplitFor(Decimal billTotal) {
    final amounts = [cash, upi, khata];
    return total == billTotal &&
        amounts.every((amount) =>
            amount >= Decimal.zero && amount == Dec.money(amount)) &&
        amounts.where((amount) => amount > Decimal.zero).length >= 2;
  }

  PaymentAllocation operator +(PaymentAllocation other) => PaymentAllocation(
        cash: cash + other.cash,
        upi: upi + other.upi,
        khata: khata + other.khata,
      );

  PaymentAllocation operator -() =>
      PaymentAllocation(cash: -cash, upi: -upi, khata: -khata);

  /// Allocate against the remaining balances so repeated partial refunds
  /// cannot overdraw a tender or leave rounding residue on a full refund.
  PaymentAllocation refund(Decimal amount) {
    if (amount == Decimal.zero || total == Decimal.zero) {
      return PaymentAllocation();
    }
    if (amount == total) return -this;
    final cashRefund = Dec.money(Dec.div(amount * cash, total));
    final rest = amount - cashRefund;
    final nonCash = upi + khata;
    final upiRefund = nonCash == Decimal.zero
        ? Decimal.zero
        : Dec.money(Dec.div(rest * upi, nonCash));
    return PaymentAllocation(
      cash: -cashRefund,
      upi: -upiRefund,
      khata: -(rest - upiRefund),
    );
  }
}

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
