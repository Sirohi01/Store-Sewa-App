import 'package:decimal/decimal.dart';

import '../../../core/utils/decimal_x.dart';
import '../../calculator/domain/units.dart';

/// One line of a purchase invoice, as the shopkeeper enters it:
/// "50 kg sugar for Rs 3,000".
class PurchaseLine {
  const PurchaseLine({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unit,
    required this.lineTotal,
  });

  final String? productId;
  final String productName;
  final Decimal quantity;
  final MeasurementUnit unit;
  final Decimal lineTotal;

  Decimal get baseQuantity => quantity * unit.factor;

  /// Cost of one base unit (one gram, one piece). Kept unrounded — rounding
  /// here and multiplying back would not reproduce the invoice total.
  Decimal get costPerBase => baseQuantity == Decimal.zero
      ? Decimal.zero
      : Dec.div(lineTotal, baseQuantity);

  /// Cost per the unit the shopkeeper actually buys in: Rs 60/kg, not
  /// Rs 0.06/g. This is the number they compare against last month's invoice.
  Decimal costPerUnit() => quantity == Decimal.zero
      ? Decimal.zero
      : Dec.money(Dec.div(lineTotal, quantity));
}

class PurchaseTotals {
  const PurchaseTotals({
    required this.total,
    required this.amountPaid,
    required this.itemCount,
  });

  final Decimal total;
  final Decimal amountPaid;
  final int itemCount;

  /// What is still owed to the supplier on this invoice.
  Decimal get outstanding => Dec.money(total - amountPaid);

  bool get isFullyPaid => outstanding <= Decimal.zero;
  bool get isOnCredit => outstanding > Decimal.zero;
}

class PurchaseService {
  const PurchaseService();

  PurchaseTotals totals({
    required List<PurchaseLine> lines,
    required Decimal amountPaid,
  }) {
    var total = Decimal.zero;
    for (final line in lines) {
      total += line.lineTotal;
    }
    return PurchaseTotals(
      total: Dec.money(total),
      amountPaid: Dec.money(amountPaid),
      itemCount: lines.length,
    );
  }

  /// Suggested selling rate from a purchase, at a target **margin** (share of
  /// the selling price). Rs 50 cost at 15% margin sells at Rs 58.82.
  ///
  /// A shop that computes markup when it means margin under-prices every item
  /// it buys, which is why the two are never mixed here.
  Decimal suggestedSellingRate({
    required Decimal costPerUnit,
    required Decimal marginPercent,
  }) {
    if (marginPercent >= Dec.hundred || marginPercent < Decimal.zero) {
      throw ArgumentError('Margin must be between 0 and 100.');
    }
    final divisor = Dec.div(Dec.hundred - marginPercent, Dec.hundred);
    return Dec.money(Dec.div(costPerUnit, divisor));
  }

  /// Balance owed to a supplier across every invoice and payment.
  ///
  /// Folded from records rather than stored, for the same reason customer
  /// khata is: a stored total drifts the moment an invoice is edited.
  Decimal supplierBalance({
    required List<Decimal> invoiceTotals,
    required List<Decimal> amountsPaid,
  }) {
    var owed = Decimal.zero;
    for (final t in invoiceTotals) {
      owed += t;
    }
    for (final p in amountsPaid) {
      owed -= p;
    }
    return Dec.money(owed);
  }
}
