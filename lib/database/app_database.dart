import 'dart:io';

import 'package:decimal/decimal.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'converters/decimal_converter.dart';

import 'daos/product_dao.dart';
import 'daos/khata_dao.dart';
import 'daos/billing_dao.dart';
import 'daos/inventory_dao.dart';
import 'tables/catalog_tables.dart';
import 'tables/transaction_tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Categories,
    CustomUnits,
    Products,
    ProductRateHistory,
    Customers,
    Suppliers,
    Bills,
    BillItems,
    HeldBills,
    KhataEntries,
    StockMovements,
    Purchases,
    PurchaseItems,
    SupplierPayments,
    Expenses,
    CashClosings,
    ExpiryBatches,
    CalculatorHistory,
  ],
  daos: [ProductDao, KhataDao, BillingDao, InventoryDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_open());

  /// Test constructor — in-memory, no file, no platform channels.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _createIndexes();
          await _seedCategories();
        },
        onUpgrade: (m, from, to) => transaction(() async {
          if (from < 2) {
            await m.createTable(supplierPayments);
          }
          if (from < 3) {
            await m.addColumn(bills, bills.cashAmount);
            await m.addColumn(bills, bills.upiAmount);
            await m.addColumn(bills, bills.khataAmount);
            await m.addColumn(billItems, billItems.costPerBase);
            await m.addColumn(billItems, billItems.returnOfItemId);
          }
          await _createIndexes();
        }),
        beforeOpen: (details) async {
          // Required for the ON DELETE CASCADE / SET NULL rules above to
          // actually fire; SQLite ignores them otherwise.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  Future<void> _createIndexes() async {
    // Chosen for the queries the app actually runs. Each index costs write
    // time, so there is no blanket index-every-column pass here.
    const statements = [
      // Product search runs on every keystroke.
      'CREATE INDEX IF NOT EXISTS idx_products_search '
          'ON products (search_index)',
      'CREATE INDEX IF NOT EXISTS idx_products_barcode '
          'ON products (barcode)',
      // Home screen favourites and recents.
      'CREATE INDEX IF NOT EXISTS idx_products_favorite '
          'ON products (is_favorite, sort_order)',
      'CREATE INDEX IF NOT EXISTS idx_products_last_used '
          'ON products (last_used_at DESC)',

      // Bill history is always date-ordered and date-filtered.
      'CREATE INDEX IF NOT EXISTS idx_bills_created '
          'ON bills (created_at DESC)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_bills_number '
          'ON bills (bill_number)',
      'CREATE INDEX IF NOT EXISTS idx_bill_items_bill '
          'ON bill_items (bill_id)',
      'CREATE INDEX IF NOT EXISTS idx_bills_return_of '
          'ON bills (return_of_bill_id)',

      // Ledger folds read every entry for one customer, oldest first.
      'CREATE INDEX IF NOT EXISTS idx_khata_customer '
          'ON khata_entries (customer_id, occurred_at)',

      // Stock folds read every movement for one product.
      'CREATE INDEX IF NOT EXISTS idx_stock_product '
          'ON stock_movements (product_id, occurred_at)',

      'CREATE INDEX IF NOT EXISTS idx_expenses_date '
          'ON expenses (occurred_at DESC)',
      'CREATE INDEX IF NOT EXISTS idx_expiry_date '
          'ON expiry_batches (expires_on)',
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_closing_day '
          'ON cash_closings (day_key)',

      // Supplier ledger folds read every payment for one supplier.
      'CREATE INDEX IF NOT EXISTS idx_supplier_payments_supplier '
          'ON supplier_payments (supplier_id, occurred_at)',
    ];

    for (final sql in statements) {
      await customStatement(sql);
    }
  }

  Future<void> _seedCategories() async {
    const defaults = [
      'Grocery',
      'Rice & Flour',
      'Pulses',
      'Oil',
      'Spices',
      'Dairy',
      'Snacks',
      'Beverages',
      'Personal Care',
      'Household',
      'Vegetables',
      'Fruits',
      'Other',
    ];

    await batch((b) {
      b.insertAll(
        categories,
        [
          for (var i = 0; i < defaults.length; i++)
            CategoriesCompanion.insert(
              id: 'cat_${defaults[i].toLowerCase().replaceAll(RegExp(r'[^a-z]'), '_')}',
              name: defaults[i],
              sortOrder: Value(i),
              isBuiltIn: const Value(true),
            ),
        ],
      );
    });
  }

  Future<void> checkpointForBackup() async {
    await customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
  }

  static Future<File> databaseFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File(p.join(dir.path, 'pramod_kirana.sqlite'));
  }
}

LazyDatabase _open() => LazyDatabase(() async {
      final file = await AppDatabase.databaseFile();
      return NativeDatabase.createInBackground(file);
    });
