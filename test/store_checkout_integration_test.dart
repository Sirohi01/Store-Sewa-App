import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pramod_kirana_sahayak/database/app_database.dart';
import 'package:pramod_kirana_sahayak/features/billing/data/bill_payment.dart';
import 'package:pramod_kirana_sahayak/features/billing/data/bill_repository.dart';
import 'package:pramod_kirana_sahayak/features/billing/data/return_repository.dart';
import 'package:pramod_kirana_sahayak/features/billing/domain/billing_service.dart';
import 'package:pramod_kirana_sahayak/features/billing/presentation/cart_controller.dart';
import 'package:pramod_kirana_sahayak/features/calculator/domain/units.dart';
import 'package:pramod_kirana_sahayak/features/products/domain/product.dart';
import 'package:pramod_kirana_sahayak/features/reports/data/report_repository.dart';
import 'package:pramod_kirana_sahayak/features/reports/domain/report_service.dart';

Decimal d(String value) => Decimal.parse(value);

void main() {
  test('split sale and partial returns reconcile stock, khata and margin',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final now = DateTime.now();
    final range = ReportRange.custom(now.subtract(const Duration(days: 1)),
        now.add(const Duration(days: 1)));
    final line = BillLine(
      productId: 'rice',
      name: 'Rice',
      baseQuantity: d('2000'),
      displayUnit: Units.kilogram,
      pricePerBase: d('0.4'),
    );
    final product = Product(
      id: 'rice',
      name: 'Rice',
      sellingPrice: d('400'),
      priceUnitId: Units.kilogram.id,
      purchasePrice: d('100'),
      trackStock: true,
      createdAt: now,
      updatedAt: now,
    );
    await db.into(db.products).insert(ProductsCompanion.insert(
          id: product.id,
          name: product.name,
          searchIndex: 'rice',
          sellingPrice: product.sellingPrice,
          priceUnitId: product.priceUnitId,
          purchasePrice: Value(d('250')),
          trackStock: const Value(true),
          currentBaseStock: Value(d('4000')),
          createdAt: now,
          updatedAt: now,
        ));
    await db.into(db.customers).insert(CustomersCompanion.insert(
          id: 'customer',
          name: 'Customer',
          searchIndex: 'customer',
          createdAt: now,
        ));

    final cart = CartState(
      entries: [CartEntry(line: line, product: product)],
      paymentMethod: PaymentMethod.split,
      customerId: 'customer',
    );
    final checkout = LocalBillRepository(db);
    final payment =
        PaymentAllocation(cash: d('200'), upi: d('300'), khata: d('300'));
    await expectLater(
      checkout.checkout(
        cart: cart.copyWith(clearCustomer: true),
        totals: cart.totals(),
        splitPayment: payment,
      ),
      throwsStateError,
    );
    expect(await db.select(db.bills).get(), isEmpty);

    final billId = await checkout.checkout(
      cart: cart,
      totals: cart.totals(),
      splitPayment: payment,
    );
    final sale = (await checkout.findById(billId))!;
    expect(sale.payment.parts.toList(), payment.parts.toList());
    final item = (await checkout.itemsFor(billId)).single;
    expect(item.costPerBase, d('0.25'));
    expect((await db.productDao.findById('rice'))!.currentBaseStock, d('2000'));

    await db
        .update(db.products)
        .write(ProductsCompanion(purchasePrice: Value(d('375'))));
    final reports = ReportRepository(db);
    expect((await reports.bundle(range)).estimatedMargin.margin, d('300'));

    final returns = ReturnRepository(db);
    expect(await returns.save(billId, {item.id: d('1000')}), d('400'));
    final afterReturn = await reports.bundle(range);
    expect(afterReturn.summary.cashSales, d('100'));
    expect(afterReturn.summary.cashRefunds, d('100'));
    expect(afterReturn.summary.upiSales, d('150'));
    expect(afterReturn.summary.khataSales, d('150'));
    expect(afterReturn.estimatedMargin.margin, d('150'));
    expect((await db.productDao.findById('rice'))!.currentBaseStock, d('3000'));
    final ledger = await db.select(db.khataEntries).get();
    expect(ledger.map((entry) => entry.amount),
        containsAll([d('300'), d('-150')]));

    await expectLater(
        returns.save(billId, {item.id: d('1001')}), throwsStateError);
    expect(await returns.save(billId, {item.id: d('1000')}), d('400'));
    final settled = await reports.bundle(range);
    expect([
      settled.summary.cashSales,
      settled.summary.upiSales,
      settled.summary.khataSales,
      settled.estimatedMargin.margin
    ], everyElement(Decimal.zero));
    expect((await db.productDao.findById('rice'))!.currentBaseStock, d('4000'));
    await expectLater(
        returns.save(billId, {item.id: d('1')}), throwsStateError);
  });

  test('v2 database keeps its bill and reports older purchase cost as unknown',
      () async {
    final location =
        await Directory.systemTemp.createTemp('store-sewa-migration-');
    addTearDown(() => location.delete(recursive: true));
    final file = File('${location.path}/store.sqlite');
    final original = AppDatabase.forTesting(NativeDatabase(file));
    final saleTime = DateTime(2026, 12, 15, 13);
    await original.billingDao.saveBill(
      bill: BillsCompanion.insert(
        id: 'legacy',
        billNumber: '20261215-0001',
        subtotal: d('50'),
        discount: Decimal.zero,
        taxableValue: d('50'),
        gst: Decimal.zero,
        total: d('50'),
        paymentMethod: 'cash',
        createdAt: saleTime,
      ),
      items: [
        BillItemsCompanion.insert(
          id: 'legacy-line',
          billId: 'legacy',
          productName: 'Rice',
          baseQuantity: d('500'),
          displayUnitId: Units.kilogram.id,
          pricePerBase: d('0.1'),
          lineTotal: d('50'),
          position: 0,
        ),
      ],
      now: saleTime,
    );
    for (final (table, column) in [
      ('bills', 'cash_amount'),
      ('bills', 'upi_amount'),
      ('bills', 'khata_amount'),
      ('bill_items', 'cost_per_base'),
      ('bill_items', 'return_of_item_id'),
    ]) {
      await original.customStatement('ALTER TABLE $table DROP COLUMN $column');
    }
    await original.customStatement('DROP INDEX idx_bills_return_of');
    await original.customStatement('PRAGMA user_version = 2');
    await original.close();

    final upgraded = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(upgraded.close);
    final bill = (await upgraded.billingDao.findById('legacy'))!;
    expect(bill.cashAmount, isNull);
    expect(bill.payment.cash, d('50'));
    final report =
        await ReportRepository(upgraded).bundle(ReportRange.today(saleTime));
    expect(report.estimatedMargin.knownCost, Decimal.zero);
    expect(report.estimatedMargin.unknownRevenue, d('50'));
  });
}
