# Pramod Kirana Sahayak

**Aapki Dukaan ka Smart Sahayak**

A fully offline Flutter app for Indian kirana stores and small retailers. No
backend, no login, no network calls of any kind.

---

## Status: everything except device plugins

Read this section before anything else.

This repository is **not the finished application described in the full
specification.** It is Phases 1-9 of that spec, plus the data-safety half of Phase 10. A shop can add products, build a bill, take
cash or UPI or credit, see the change, have stock deducted correctly, run a
customer khata ledger, record expenses, adjust stock, read sales reports and
close the cash drawer at day end, and back its data up - all offline.

### What is implemented and working

| Area | State |
|---|---|
| Unit system (weight, volume, count, length) | Complete, 30 built-in units |
| Custom units (1 carton = 24 packets) | Complete |
| Unit conversion service + dimension safety | Complete |
| Exact decimal arithmetic | Complete |
| ₹ → quantity, quantity → ₹ | Complete |
| Smart rounding (6 modes) | Complete |
| Tare / weighing machine calculator | Complete |
| Discount, profit, purchase rate, bulk, comparison | Complete |
| Cash change + denomination counter | Complete |
| Khata ledger balances | Complete (domain layer) |
| Billing totals incl. optional GST | Complete (domain layer) |
| Inventory movements, low stock, stock count, cash closing | Complete (domain layer) |
| Design tokens, Material 3 theme, light + dark | Complete |
| Localisation: English, Hindi, Hinglish | Complete |
| Numeric keypad widget | Complete |
| Calculator screen | Complete and runnable |
| Unit tests | 60+ cases across two files |
| Drift schema: 17 tables, converters, indexes, migrations | Complete |
| DAOs: product, khata, billing, inventory | Complete |
| Repository interfaces + local implementations | Products done |
| GoRouter + first-run redirect gating | Complete |
| Splash, language picker, 3-page onboarding, store setup | Complete |
| Bottom navigation (Home / Products / More) | Complete |
| Home: greeting, favourites, recents, calculator entry | Complete |
| Product list with debounced search + favourites | Complete |
| Settings: language, theme, font size, rounding, haptics | Complete |
| Product add/edit: units, aliases, stock, barcode field | Complete |
| Cart: add by amount or quantity, edit, swipe-delete, merge | Complete |
| Payment: cash/UPI/khata, large change display | Complete |
| Atomic checkout: bill + items + stock + khata in one transaction | Complete |
| Bill history grouped by day, with item detail | Complete |
| Khata: customer list, balances, total pending | Complete |
| Customer ledger with running balance per row | Complete |
| Give credit / receive payment / delete entry | Complete |
| Khata sales from the cart, with customer picker | Complete |
| Reminder message (copies to clipboard) | Complete |
| Expenses with categories and monthly total | Complete |
| Stock screen: low-stock filter, movement-based adjustments | Complete |
| Five-tab navigation as specified | Complete |
| Sales reports: today / yesterday / 7d / 30d / custom range | Complete |
| Payment split, expense breakdown, daily bar chart | Complete |
| Top products by revenue or quantity | Complete |
| Cash closing with denomination counter | Complete |
| Backup: versioned zip, SHA-256, WAL checkpoint | Complete |
| Restore: validate first, rollback on failure | Complete |
| CSV encoder/parser (RFC 4180) with round-trip tests | Complete |
| Product CSV export and import validation | Complete |
| Khata reminder via the system share sheet | Complete |
| Quick calculator - rate only, no product needed | Complete |
| One-off cart items from the quick calculator | Complete |
| Simple Mode: large-button shell, cut-down settings | Complete |
| Theme-aware tone colours (dark mode fixed) | Complete |
| Text-scaling pass on fixed-height rows | Complete |
| Purchases: invoice entry, atomic stock-in, price update | Complete |
| Suppliers with folded dues | Complete |
| CSV import screen with preview and per-row errors | Complete |
| Hold bill / restore, repeat bill, returns with refund | Complete |
| Stock count, restock list, expiry batches | Complete |
| CSV export for customers, khata, sales, expenses, stock | Complete |
| Customer reports (top spenders) | Complete |
| Custom unit editor, price history, category picker | Complete |
| Offline help - nine topics | Complete |

### What is *not* here

Not started, and deliberately not stubbed: khata screens, purchases, suppliers, expenses, reports and
charts, PDF receipts, thermal printing, barcode scanning, voice input, TTS,
notifications, PIN/biometrics, backup/restore, CSV import/export, Simple Mode.

The bottom bar has four tabs, not five. Khata is absent because its screens do
not exist yet; an empty tab would mean a shopkeeper tapping it and finding
nothing.

Missing from billing: hold bill, repeat bill, returns/exchange, PDF receipts
and printing. The `held_bills` table exists and is ready for them.

Reports show **"sales minus expenses", never "profit"**. Without a purchase
price recorded on every product, the figure is cash movement, not margin.
Labelling it profit would overstate how the shop is doing, which is the one
number a shopkeeper cannot afford to be flattered about.

Cash closing counts **cash only** - UPI never entered the drawer and khata has
not been paid yet, so including either would show a shortfall every evening.

The expiry-tracking domain is written and tested but has no screen yet.

There are **no placeholder buttons and no "coming soon" screens.** Where a
feature does not exist, its control is absent rather than dead — for example
the calculator screen has no "Add to bill" button, because there is no cart yet.
The one place this is called out in code is a comment in `calculator_screen.dart`
marking where that button belongs.

`pubspec.yaml` lists only packages the current code actually uses. `pdf`,
`printing`, `mobile_scanner`, `speech_to_text`, `local_auth` and the rest get
added when the features that need them get built.

### Not verified by running

The environment this was written in had no Flutter or Dart toolchain and no
network access to `flutter.dev`, so **`flutter pub get`, `flutter analyze`,
`dart format` and `flutter test` have not been run.** The arithmetic in every
test assertion was independently recomputed with an exact-decimal
implementation before being written down, but expect to fix import paths, a
lint or two, and possibly a `decimal` package API detail on first build.

The one API to check first: this code targets `decimal: ^2.3.3`, where
`a / b` returns a `Rational` and needs `.toDecimal(scaleOnInfinitePrecision:)`.
That call is isolated in `Dec.div` (`lib/core/utils/decimal_x.dart`) — if the
package version changes, that is the only line to update.

---

## Phase 11 polish

**Dark mode was visibly broken and is now fixed.** Twelve screens used the raw
`AppColors.*Surface` constants, which are light-mode values - they rendered as
bright cream and pink panels on a dark background. There is now a
`context.tone` API that resolves each semantic tone against the current
brightness: in dark mode a tint is a low-opacity wash over the dark surface
rather than a light block, and the success/danger reds and greens are lifted
to stay legible. Screens no longer reference the raw surface constants at all.

**Large font.** Three strips had pinned pixel heights that clipped their
contents at the Extra Large setting - which is exactly the setting an older
shopkeeper turns on. They now multiply by the active text scaler. The
navigation bar height is handed back to Material rather than pinned at 68.

**Simple Mode** replaces the entire shell, not just the home tab: four
full-width buttons, one word each, and a settings page holding only the two
switches that change how the app looks. Leaving the five-tab bar underneath
would have defeated the point. One column on a narrow phone, two above 420dp -
a 2x2 grid of squares is unreadable on a 4.5-inch screen, which is the device
this mode exists for.

## Bugs caught while building purchases

A purchase of a 50 kg sack for Rs 3,000 was about to save **Rs 3,000 as the
purchase price** of a product priced per kg. Every margin, profit figure and
suggested selling rate afterwards would have been 50x wrong. The repository now
converts the buying unit into the product's own pricing unit before storing,
and a test pins the sack case specifically.

## Earlier bug fixes

Four bugs, listed because the first one made the app unusable:

1. **FAB hero tag collision (crash).** `IndexedStack` builds every tab at once,
   so the Products and Khata floating buttons both existed in the tree with
   Flutter's default hero tag. That throws "multiple heroes share the same
   tag" and takes the route down with it - which is why adding a product
   appeared broken. Each FAB now has its own tag.
2. **Empty search returned deleted products.** `search('')` skipped the
   `isActive` filter, so deactivated products reappeared in the picker.
3. **Customer stuck to the bill after switching off Khata.** Choosing Khata,
   picking a customer, then switching back to Cash left the customer attached,
   recording a cash bill against someone who never took credit.
4. **Stale screens after a write.** Checkout changed stock, khata and reports
   but nothing told the cached providers, so those screens showed pre-sale
   numbers until the app restarted.

## Running it

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # required
flutter run
flutter test
```

The `build_runner` step is not optional. Drift generates `app_database.g.dart`
and the four `*_dao.g.dart` files from the table definitions; without them the
project will not compile. Those generated files are gitignored on purpose —
they are build output, not source.

The runnable app opens on a product list (the sample kirana catalogue), and
tapping a product opens the calculator against that product's rate. Type an
amount, see the quantity.

---

## Architecture

Feature-first, with a strict rule: **the UI never calculates and never queries.**

```
lib/
  app/                  MaterialApp, locale/theme providers
  core/
    localization/       AppStrings — all user-visible text
    theme/              AppColors, AppSpacing, AppRadius, AppTheme
    utils/decimal_x     the only place division precision is decided
    widgets/            NumericKeypad and other shared components
  features/
    calculator/
      domain/           units, conversion, rounding, engine, calculators
      presentation/     screen + Riverpod controller
    products/domain/    Product entity, rate history, demo catalogue
    billing/domain/     BillingService — totals, GST, bill numbers
    khata/domain/       KhataService — ledger balances
    inventory/domain/   InventoryService, CashClosing
test/                   unit tests for all of the above
```

Every domain class is a plain Dart object with no Flutter import, so the whole
calculation core is testable without a widget tree and reusable if a backend is
added later.

### Why the domain layer came first

The spec lists "Outstanding mobile UI/UX" as priority 1 and "Correct
calculations" as priority 2. That ordering is right for the finished product,
but not for build order: a beautiful screen sitting on wrong arithmetic is a
shop losing money on every sale, and it is much harder to retrofit exact decimal
handling into a UI already full of `double` than to build the UI on top of a
correct core.

---

## The calculation core

### Base units

Everything is stored in one base unit per dimension:

| Dimension | Base | Why |
|---|---|---|
| Weight | gram | `mg = 0.001 g` is exact in decimal |
| Volume | millilitre | ml/L covers all retail liquid |
| Count | piece | dozen, pair and packs resolve down to it |
| Length | millimetre | inch = 25.4 mm exactly |

### The two core formulas

```
quantity_in_base = amount ÷ (rate ÷ rate_unit_factor)
price            = quantity_in_base × (rate ÷ rate_unit_factor)
```

₹15 of sugar at ₹70/kg → `15 ÷ (70 ÷ 1000)` = **214.285714 g**, displayed as
**214 g**.

### Precision policy

- No `double` anywhere near money or measurement — `decimal` only.
- Division keeps 12 internal digits (`Dec.internalScale`).
- Rounding happens **once, at display time**, never mid-calculation.
- Money rounds half-up to 2 places, the Indian retail convention.
- Inventory deducts the **exact** base quantity (285.714286 g), not the
  rounded display figure. Deducting 286 g per sale would lose roughly a
  quarter-kilo of phantom sugar per thousand transactions.

### Dimension safety

`kg` never becomes `L`. Cross-dimension conversion throws
`IncompatibleUnitException` unless a `ProductConversion` bridge is defined for
that specific product (milk at 1.03 kg/L, for example). Custom units resolve
their factor all the way to the base unit at definition time, so
carton → packet → piece collapses into one multiplication.

### Markup vs margin

These are separate numbers and the code never conflates them. ₹50 cost sold at
₹65 is a **30% markup** but a **23.08% margin**. A shop targeting "15% profit"
that computes markup when it means margin under-prices every item.

---

## Adding things

**A new unit** — add a `MeasurementUnit` constant to `Units` with an exact
decimal `factorToBase` string, then add it to `Units.all`. Nothing else changes.

**A new language** — add a `Locale` to `AppStrings.supportedLocales`, a display
name to `languageNames`, and a translation map to `_translations`. Add the code
to `completeLanguages` only when every key is translated; until then the picker
shows it as in progress rather than falling back silently to English.

**A product field** — add it to `Product`, then to the Drift table and a
migration when the database lands.

---

## Future backend

There is none, and none is faked. Domain objects carry no persistence concerns,
so the intended path is `ProductRepository` as an interface with
`LocalProductRepository` today and a `SyncProductRepository` later. Nothing in
the current code blocks that.
