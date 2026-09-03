import 'package:decimal/decimal.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/decimal_x.dart';
import '../../calculator/domain/units.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../products/domain/product.dart';
import '../domain/billing_service.dart';

/// A cart line plus the product it came from, so stock can be deducted and the
/// row can be re-edited without another database lookup.
class CartEntry {
  const CartEntry({required this.line, required this.product});

  final BillLine line;
  final Product? product;

  CartEntry withLine(BillLine newLine) =>
      CartEntry(line: newLine, product: product);
}

class CartState {
  const CartState({
    this.entries = const [],
    this.billDiscount,
    this.customerId,
    this.paymentMethod = PaymentMethod.cash,
  });

  final List<CartEntry> entries;
  final Decimal? billDiscount;
  final String? customerId;
  final PaymentMethod paymentMethod;

  bool get isEmpty => entries.isEmpty;
  List<BillLine> get lines => [for (final e in entries) e.line];

  BillTotals totals({GstMode gstMode = GstMode.none, Decimal? gstPercent}) =>
      const BillingService().totals(
        lines: lines,
        billDiscount: billDiscount,
        gstMode: gstMode,
        gstPercent: gstPercent,
      );

  CartState copyWith({
    List<CartEntry>? entries,
    Decimal? billDiscount,
    String? customerId,
    PaymentMethod? paymentMethod,
    bool clearDiscount = false,
    bool clearCustomer = false,
  }) =>
      CartState(
        entries: entries ?? this.entries,
        billDiscount:
            clearDiscount ? null : (billDiscount ?? this.billDiscount),
        customerId: clearCustomer ? null : (customerId ?? this.customerId),
        paymentMethod: paymentMethod ?? this.paymentMethod,
      );
}

final cartControllerProvider =
    NotifierProvider<CartController, CartState>(CartController.new);

class CartController extends Notifier<CartState> {
  @override
  CartState build() => const CartState();
  void addLooseByAmount({
    required Product product,
    required Decimal baseQuantity,
    required Decimal amount,
  }) {
    final registry = ref.read(unitRegistryProvider);
    final unit = registry.require(product.priceUnitId);
    final displayUnit = Units.baseOf(unit.dimension);

    _append(
      CartEntry(
        product: product,
        line: BillLine(
          productId: product.id,
          name: product.name,
          baseQuantity: baseQuantity,
          displayUnit: displayUnit,
          pricePerBase: Dec.div(product.sellingPrice, unit.factor),
          overriddenTotal: amount,
        ),
      ),
    );
  }

  /// Adds a measured or counted quantity, priced from the rate.
  void addByQuantity({
    required Product product,
    required Decimal quantity,
    required MeasurementUnit quantityUnit,
  }) {
    final registry = ref.read(unitRegistryProvider);
    final priceUnit = registry.require(product.priceUnitId);

    _append(
      CartEntry(
        product: product,
        line: BillLine(
          productId: product.id,
          name: product.name,
          baseQuantity: quantity * quantityUnit.factor,
          displayUnit: quantityUnit,
          pricePerBase: Dec.div(product.sellingPrice, priceUnit.factor),
        ),
      ),
    );
  }

  /// Adds a one-off line from the quick calculator, where no product exists.
  ///
  /// [CartEntry.product] stays null, so no stock is deducted at checkout —
  /// there is nothing to deduct it from. The bill still prints the item
  /// correctly because bill items store their own name.
  void addQuickItem({
    required String name,
    required Decimal baseQuantity,
    required Decimal amount,
    required MeasurementUnit displayUnit,
  }) {
    state = state.copyWith(
      entries: [
        ...state.entries,
        CartEntry(
          product: null,
          line: BillLine(
            productId: 'quick_${DateTime.now().microsecondsSinceEpoch}',
            name: name,
            baseQuantity: baseQuantity,
            displayUnit: displayUnit,
            pricePerBase: baseQuantity == Decimal.zero
                ? Decimal.zero
                : Dec.div(amount, baseQuantity),
            overriddenTotal: amount,
          ),
        ),
      ],
    );
  }

  /// Merges with an existing row for the same product instead of stacking two
  /// identical lines, unless the earlier row had a typed-in total that would
  /// be lost by merging.
  void _append(CartEntry entry) {
    final index = state.entries.indexWhere(
      (e) =>
          e.line.productId == entry.line.productId &&
          e.line.overriddenTotal == null &&
          entry.line.overriddenTotal == null,
    );

    if (index == -1) {
      state = state.copyWith(entries: [...state.entries, entry]);
      return;
    }

    final existing = state.entries[index];
    final merged = existing.withLine(
      existing.line.copyWith(
        baseQuantity: existing.line.baseQuantity + entry.line.baseQuantity,
      ),
    );
    final next = [...state.entries]..[index] = merged;
    state = state.copyWith(entries: next);
  }

  void updateQuantity(int index, Decimal newBaseQuantity) {
    if (newBaseQuantity <= Decimal.zero) {
      removeAt(index);
      return;
    }
    final entry = state.entries[index];
    final next = [...state.entries]..[index] = entry.withLine(
        entry.line.copyWith(baseQuantity: newBaseQuantity),
      );
    state = state.copyWith(entries: next);
  }

  void setLineDiscount(int index, Decimal? discount) {
    final entry = state.entries[index];
    final next = [...state.entries]..[index] =
        entry.withLine(entry.line.copyWith(lineDiscount: discount));
    state = state.copyWith(entries: next);
  }

  void removeAt(int index) {
    final next = [...state.entries]..removeAt(index);
    state = state.copyWith(entries: next);
  }

  void setBillDiscount(Decimal? discount) => state = discount == null
      ? state.copyWith(clearDiscount: true)
      : state.copyWith(billDiscount: discount);

  void setPaymentMethod(PaymentMethod method) =>
      state = state.copyWith(paymentMethod: method);

  void setCustomer(String? customerId) {
    state = customerId == null
        ? state.copyWith(clearCustomer: true)
        : state.copyWith(customerId: customerId);
  }

  void clear() => state = const CartState();

  /// Restores a cart from a held bill.
  void restore(CartState restored) => state = restored;

  /// Serialises the cart for the `held_bills` table.
  ///
  /// Lines are stored with their own name and price, not just a product id.
  /// A bill held overnight must reopen with the price it was quoted at, even
  /// if the shopkeeper repriced the product in the morning.
  Map<String, Object?> toJson() => {
        'customerId': state.customerId,
        'paymentMethod': state.paymentMethod.name,
        'billDiscount': state.billDiscount?.toString(),
        'lines': [
          for (final e in state.entries)
            {
              'productId': e.line.productId,
              'name': e.line.name,
              'baseQuantity': e.line.baseQuantity.toString(),
              'displayUnitId': e.line.displayUnit.id,
              'pricePerBase': e.line.pricePerBase.toString(),
              'lineDiscount': e.line.lineDiscount?.toString(),
              'overriddenTotal': e.line.overriddenTotal?.toString(),
              'hadProduct': e.product != null,
            },
        ],
      };

  /// Rebuilds a cart from held JSON.
  ///
  /// Products are looked up again so stock can still be deducted at checkout.
  /// A product deleted while the bill was held simply loses its stock link —
  /// the line survives, because the customer is still standing there with it.
  Future<void> restoreFromJson(
    Map<String, Object?> json,
    Future<Product?> Function(String id) findProduct,
  ) async {
    final registry = ref.read(unitRegistryProvider);
    final rawLines = (json['lines'] as List?) ?? const [];
    final entries = <CartEntry>[];

    for (final raw in rawLines) {
      final map = raw as Map<String, Object?>;
      final unit = registry.lookup(map['displayUnitId'] as String? ?? 'g');
      if (unit == null) continue;

      final productId = map['productId'] as String? ?? '';
      final product = (map['hadProduct'] as bool? ?? false)
          ? await findProduct(productId)
          : null;

      Decimal? optional(String key) {
        final value = map[key] as String?;
        return value == null ? null : Dec.parse(value);
      }

      entries.add(
        CartEntry(
          product: product,
          line: BillLine(
            productId: productId,
            name: map['name'] as String? ?? 'Item',
            baseQuantity: Dec.parse(map['baseQuantity'] as String? ?? '0'),
            displayUnit: unit,
            pricePerBase: Dec.parse(map['pricePerBase'] as String? ?? '0'),
            lineDiscount: optional('lineDiscount'),
            overriddenTotal: optional('overriddenTotal'),
          ),
        ),
      );
    }

    state = CartState(
      entries: entries,
      customerId: json['customerId'] as String?,
      billDiscount: (json['billDiscount'] as String?) == null
          ? null
          : Dec.parse(json['billDiscount']! as String),
      paymentMethod: PaymentMethod.values.firstWhere(
        (m) => m.name == json['paymentMethod'],
        orElse: () => PaymentMethod.cash,
      ),
    );
  }

  /// Loads a past bill's items back into the cart for a repeat sale.
  ///
  /// Prices come from the *current* product, not the old bill: repeating a
  /// three-month-old bill should charge today's rates, not last quarter's.
  Future<void> loadRepeat(
    List<
            ({
              String? productId,
              String name,
              Decimal baseQuantity,
              String unitId
            })>
        items,
    Future<Product?> Function(String id) findProduct,
  ) async {
    final registry = ref.read(unitRegistryProvider);
    final entries = <CartEntry>[];

    for (final item in items) {
      final unit = registry.lookup(item.unitId);
      if (unit == null) continue;

      final product =
          item.productId == null ? null : await findProduct(item.productId!);

      final pricePerBase = product == null
          ? Decimal.zero
          : Dec.div(
              product.sellingPrice,
              registry.require(product.priceUnitId).factor,
            );

      entries.add(
        CartEntry(
          product: product,
          line: BillLine(
            productId: item.productId ?? 'repeat_${entries.length}',
            name: item.name,
            baseQuantity: item.baseQuantity,
            displayUnit: unit,
            pricePerBase: pricePerBase,
          ),
        ),
      );
    }

    state = CartState(entries: entries);
  }
}
