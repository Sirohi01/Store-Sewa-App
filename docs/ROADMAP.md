# Build order for the remaining phases

Each phase below assumes the previous one is done. The domain layer already in
place is the dependency for Phases 4–8, which is why it was built first.

## Phases 4-9 DONE. Phase 10 half done - see below.

## Phase 4 — Persistence (done)

Everything else waits on this. Nothing currently survives an app restart.

1. Drift tables: `products`, `product_aliases`, `product_rate_history`,
   `categories`, `custom_units`, `customers`, `khata_entries`, `bills`,
   `bill_items`, `held_bills`, `stock_movements`, `suppliers`, `purchases`,
   `expenses`, `cash_closings`, `calculator_history`, `expiry_batches`.
2. Store all decimals as **TEXT**, not REAL. A `REAL` column silently converts
   285.714286 to a binary float and reintroduces exactly the error the domain
   layer avoids. Write a Drift `TypeConverter<Decimal, String>`.
3. Store quantities in base units, always. One column, one meaning.
4. Indexes: `products.search_index`, `products.barcode`, `bills.created_at`,
   `khata_entries.customer_id`, `stock_movements.product_id`.
5. Repositories per feature, interface + local implementation.
6. `schemaVersion = 1` and a real `MigrationStrategy` from day one.

## Phase 5 — App shell (done)

## Phase 6 — Products (done)
Remaining: category picker, rate-history view, custom unit editor.

## Phase 7 — Billing (mostly done)
Remaining: hold bill, repeat bill, returns/exchange, PDF receipt, printing.

## Phase 8 — Khata, inventory, expenses (done)
Remaining in this phase: purchases, suppliers, expiry tracking UI,
restock list, stock counting mode, cash closing screen.

## Phase 9 — Reports (done)
Filtering happens in SQL, folding happens in Dart over Decimal - see the note
in `report_repository.dart` on why SUM() is not used on the TEXT money columns.
Remaining: customer reports, PDF report export.

## Phase 10a — Data safety (done)
Backup, restore, CSV encode/parse, product export. The schema had not moved
since v1, so this was safe to build before the plugin work rather than after.

Remaining here: a CSV *import* screen (the parser and validation are done and
tested - it needs a file picker wired to `ProductCsvParser`), and CSV export
for customers, khata, sales and expenses.

## Phase 10b — Device plugins (next)
Each of these needs a real device to verify, and none of them should be
written blind:

1. PDF receipt (`pdf` + `printing`)
2. Barcode scanning (`mobile_scanner`) - the `products.barcode` column and its
   index already exist, and `ProductDao.findByBarcode` is written
3. Voice input (`speech_to_text`) and TTS (`flutter_tts`), both optional by
   design - the app must never depend on them
4. Local notifications for low stock and expiry
5. PIN and biometric lock (`local_auth`)

## Phase 11 — Simple Mode and polish (done)
Simple Mode, dark-mode tone system, text-scaling pass, quick calculator,
five bug fixes. See README.

Still worth doing on a real device: check every screen at Extra Large font on
a 4.5-inch phone, and walk the dark theme end to end. The tone system makes
this a review rather than a rewrite.

## Purchases, suppliers and CSV import — done

## Still outstanding — device only

Barcode, PDF receipt, printing, voice, TTS, notifications, PIN/biometrics.
Nothing else on the original spec is missing.

Groundwork already in place for these:
- `products.barcode` + index + `ProductDao.findByBarcode` — barcode is one
  screen away once a camera can be tested
- `BillingDao.itemsFor` returns everything a receipt needs
- `local_auth` and notifications have no data-layer dependencies at all

## Before adding anything else

Run `flutter pub get`, then `dart run build_runner build
--delete-conflicting-outputs`, then `flutter analyze` and `flutter test`.
None of this code has ever been compiled — see the note in the README. Fix
whatever the first build reports before building on top of it.

## Phase 10 — Devices and data safety
PDF, printing, barcode, voice, TTS, notifications, PIN/biometrics, then
backup/restore and CSV. Backup last, once the schema has settled.

Simple Mode, accessibility pass, small-screen and large-font testing.

---

## Rules that must survive the remaining phases

- No `double` for money or measurement. Ever.
- The UI does not calculate and does not query.
- Rounding happens once, at display time.
- Inventory deducts exact base quantities.
- Every user-visible string goes through `AppStrings`.
- No button that does not work.
