import '../../../core/utils/decimal_x.dart';
import '../../../database/app_database.dart';
import '../../billing/data/bill_payment.dart';
import 'csv_service.dart';

/// Builds CSV files for every table a shopkeeper might want outside the app —
/// for an accountant, a spreadsheet, or simply as a second copy.
///
/// Dates are written ISO-first (yyyy-MM-dd) so a spreadsheet sorts them
/// correctly. dd/MM/yyyy sorts alphabetically and scrambles the year.
class ExportService {
  const ExportService(this._db);

  final AppDatabase _db;

  static String _date(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<String> customers() async {
    final rows = await _db.select(_db.customers).get();
    final balances = await _db.khataDao.allBalances();

    return Csv.encode([
      ['name', 'phone', 'address', 'balance', 'created'],
      for (final c in rows)
        [
          c.name,
          c.phone ?? '',
          c.address ?? '',
          Dec.moneyString(balances[c.id] ?? Dec.zero),
          _date(c.createdAt),
        ],
    ]);
  }

  Future<String> khata() async {
    final entries = await _db.select(_db.khataEntries).get();
    final customers = {
      for (final c in await _db.select(_db.customers).get()) c.id: c.name,
    };

    return Csv.encode([
      ['date', 'customer', 'type', 'amount', 'note'],
      for (final e in entries)
        [
          _date(e.occurredAt),
          customers[e.customerId] ?? e.customerId,
          e.type,
          Dec.moneyString(e.amount),
          e.note ?? '',
        ],
    ]);
  }

  Future<String> sales() async {
    final bills = await _db.select(_db.bills).get();

    return Csv.encode([
      [
        'date',
        'bill_number',
        'payment',
        'subtotal',
        'discount',
        'gst',
        'total',
        'voided',
        'cash_amount',
        'upi_amount',
        'khata_amount',
      ],
      for (final b in bills)
        [
          _date(b.createdAt),
          b.billNumber,
          b.paymentMethod,
          Dec.moneyString(b.subtotal),
          Dec.moneyString(b.discount),
          Dec.moneyString(b.gst),
          Dec.moneyString(b.total),
          // Voided bills are exported and flagged rather than hidden, so the
          // file reconciles against the bill numbers, which have no gaps.
          b.isVoided ? 'yes' : 'no',
          Dec.moneyString(b.payment.cash),
          Dec.moneyString(b.payment.upi),
          Dec.moneyString(b.payment.khata),
        ],
    ]);
  }

  Future<String> expenses() async {
    final rows = await _db.select(_db.expenses).get();

    return Csv.encode([
      ['date', 'category', 'amount', 'payment', 'note'],
      for (final e in rows)
        [
          _date(e.occurredAt),
          e.category,
          Dec.moneyString(e.amount),
          e.paymentMethod ?? '',
          e.note ?? '',
        ],
    ]);
  }

  Future<String> stockMovements() async {
    final rows = await _db.select(_db.stockMovements).get();
    final products = {
      for (final p in await _db.select(_db.products).get()) p.id: p.name,
    };

    return Csv.encode([
      ['date', 'product', 'type', 'quantity_base_units', 'note'],
      for (final m in rows)
        [
          _date(m.occurredAt),
          products[m.productId] ?? m.productId,
          m.type,
          m.signedBaseQuantity.toString(),
          m.note ?? '',
        ],
    ]);
  }

  /// Every export, keyed by the filename it should be written to.
  Future<Map<String, String>> everything() async => {
        'customers.csv': await customers(),
        'khata.csv': await khata(),
        'sales.csv': await sales(),
        'expenses.csv': await expenses(),
        'stock_movements.csv': await stockMovements(),
      };
}
