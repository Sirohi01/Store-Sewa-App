import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../database/app_database.dart';
import '../../calculator/domain/units.dart';
import '../../calculator/presentation/calculator_controller.dart';
class CustomUnitScreen extends ConsumerStatefulWidget {
  const CustomUnitScreen({super.key});

  @override
  ConsumerState<CustomUnitScreen> createState() => _CustomUnitScreenState();
}

class _CustomUnitScreenState extends ConsumerState<CustomUnitScreen> {
  List<CustomUnit> _units = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final units =
        await ref.read(databaseProvider).productDao.allCustomUnits();
    if (mounted) {
      setState(() {
      _units = units;
      _loading = false;
    });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Custom units')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_custom_unit',
        onPressed: _define,
        icon: const Icon(Icons.add),
        label: const Text('Unit'),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, 96,),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        'Define units your shop buys and sells in. '
                        'For example 1 carton = 24 packets, or 1 bag = 50 kg. '
                        'They then work everywhere a normal unit works.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (_units.isEmpty)
                    const Card(
                      child: ListTile(title: const Text('No custom units yet')),
                    )
                  else
                    for (final u in _units)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Card(
                          child: ListTile(
                            title: Text(u.code),
                            subtitle: Text(
                              '1 ${u.code} = ${Dec.trim(u.containsQuantity)} ${u.baseUnitId}',
                            ),
                            trailing: Text(u.dimension,
                                style:
                                    Theme.of(context).textTheme.bodyMedium,),
                          ),
                        ),
                      ),
                ],
              ),
      ),
    );
  }

  Future<void> _define() async {
    final registry = ref.read(unitRegistryProvider);
    final code = TextEditingController();
    final quantity = TextEditingController();
    var baseUnitId = Units.piece.id;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: StatefulBuilder(
          builder: (ctx, setSheetState) => Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('New unit').textTheme.titleLarge,),
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  controller: code,
                  autofocus: true,
                  decoration: const InputDecoration(
                      labelText: 'Unit'Name, hintText: 'carton',),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: quantity,
                        keyboardType:
                            const TextInputType.numberWithOptions(
                                decimal: true,),
                        decoration: const InputDecoration(
                            labelText: 'Contains', hintText: '24',),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: baseUnitId,
                        isExpanded: true,
                        decoration:
                            const InputDecoration(labelText: 'of unit'),
                        items: [
                          for (final u in Units.all)
                            DropdownMenuItem(value: u.id, child: Text(u.code)),
                        ],
                        onChanged: (v) =>
                            setSheetState(() => baseUnitId = v!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                FilledButton(
                  onPressed: () async {
                    final qty = Dec.tryParse(quantity.text);
                    if (code.text.trim().isEmpty ||
                        qty == null ||
                        qty <= Decimal.zero) {
                      return;
                    }

                    final base = registry.require(baseUnitId);
                    final now = DateTime.now();

                    await ref
                        .read(databaseProvider)
                        .productDao
                        .insertCustomUnit(
                          CustomUnitsCompanion.insert(
                            id: 'unit_${now.microsecondsSinceEpoch}',
                            code: code.text.trim(),
                            dimension: base.dimension.name,
                            // Resolved to the base unit now, not at use time.
                            factorToBase: qty * base.factor,
                            baseUnitId: baseUnitId,
                            containsQuantity: qty,
                            createdAt: now,
                          ),
                        );

                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Save unit'),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
            ),
          ),
        ),
      ),
    );

    code.dispose();
    quantity.dispose();
    // The engine's registry is built at startup, so a new unit needs a
    // restart to appear in pickers. Said plainly rather than silently.
    if (mounted) {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: const Text('Saved. Restart the app to use it in pickers.'),
          ),
        );
      }
    }
  }
}

/// Price history for one product.
class RateHistoryScreen extends ConsumerWidget {
  const RateHistoryScreen({
    super.key,
    required this.productId,
    required this.productName,
  });

  final String productId;
  final String productName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);

    return Scaffold(
      appBar: AppBar(title: Text('$productName — price history')),
      body: SafeArea(
        child: StreamBuilder<List<ProductRateHistoryData>>(
          stream: db.productDao.watchRateHistory(productId),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final history = snapshot.data!;
            if (history.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.xl),
                  child: const Text('This price has not changed yet.'),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: history.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) {
                final h = history[i];
                final increased = h.newPrice > h.oldPrice;

                return Card(
                  child: ListTile(
                    shape: const RoundedRectangleBorder(
                        borderRadius: AppRadius.md,
                    ),
                    leading: Icon(
                      increased ? Icons.trending_up : Icons.trending_down,
                      color: context.tone.content(
                          increased ? AppTone.danger : AppTone.success,
                      ),
                    ),
                    title: Text(
                      '₹${Dec.moneyString(h.oldPrice)}  →  '
                      '₹${Dec.moneyString(h.newPrice)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      '${h.changedAt.day}/${h.changedAt.month}/${h.changedAt.year}'
                      '  per ${h.unitId}',
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Offline help. Static content, no network, available before the shopkeeper
/// has any data to experiment on.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const _topics = <({String title, String body})>[
    (
      title: 'Rupees to quantity',
      body: 'Pick a product, or open the Quick calculator and type a rate. '
          'Enter what the customer is spending and the app shows how much to '
          'weigh out. Sugar at ₹70/kg, ₹15 asked for, means 214 g.\n\n'
          'The exact figure and what the rounded amount is really worth are '
          'both shown, so you can see if you are giving a little extra.',
    ),
    (
      title: 'Adding a product',
      body: 'Products tab, then New. Only three things are required: a name, '
          'a price, and the unit that price is for. Everything else — local '
          'name, other names, stock, barcode — is optional and can be added '
          'later.\n\n'
          'Long-press any product in the list to edit it.',
    ),
    (
      title: 'Making a bill',
      body: 'Bill tab, then Add item. You can enter either a rupee amount or '
            'a quantity, whichever the customer said.\n\n'
          'Swipe a row left to remove it, or tap it to change the quantity. '
          'Tap Payment when done, enter the cash received, and the change is '
          'shown in large type.',
    ),
    (
      title: 'Holding a bill',
      body: 'If a customer goes back for one more thing, tap Hold this bill '
          'and give it a name. Start the next customer straight away. Open '
          'the pause icon at the top of the Bill tab to bring it back.\n\n'
          'Held bills survive closing the app.',
    ),
    (
      title: 'Khata',
      body: 'Add a customer in the Khata tab. Their balance is worked out '
          'from every credit and payment, so it is always correct even if you '
          'edit or delete an entry.\n\n'
          'To sell on credit, choose Khata at payment and pick the customer. '
          'The amount goes onto their account automatically.',
    ),
    (
      title: 'Stock',
      body: 'Turn on stock tracking while editing a product. Sales then '
          'deduct automatically, at the exact quantity — not rounded.\n\n'
          'Use Stock count to type what is physically on the shelf; any '
          'difference is recorded as an adjustment so you can see it later.',
    ),
    (
      title: 'Backup — read this one',
      body: 'This app keeps everything on this phone. There is no server. '
          'If the phone is lost or wiped, the data goes with it.\n\n'
          'Go to More, then Backup, and tap Create backup. Then share it to '
          'yourself — email, cloud drive, anywhere off this phone. A backup '
          'sitting only on the same phone protects you from nothing.\n\n'
          'Do this weekly.',
    ),
    (
      title: 'Restoring a backup',
      body: 'More, then Backup, then the restore arrow next to a saved '
          'backup. You are shown what is inside it and asked to confirm '
          'before anything is replaced.\n\n'
          'If a backup file is damaged or incomplete, the app refuses it and '
          'leaves your data untouched. Close and reopen the app after a '
          'restore.',
    ),
    (
      title: 'Units',
      body: 'Weight, volume, count and length are all supported. The app will '
          'not convert kilograms into litres, because that depends on the '
          'product.\n\n'
          'To define your own — 1 carton = 24 packets, 1 bag = 50 kg — go to '
          'More, then Custom units. Restart the app afterwards.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            for (final topic in _topics)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Card(
                  child: ExpansionTile(
                    shape: const RoundedRectangleBorder(
                        borderRadius: AppRadius.md,
                    ),
                    title: Text(topic.title,
                        style: Theme.of(context).textTheme.titleMedium,
                    ),
                    childrenPadding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg,
                    ),
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(topic.body,
                            style: Theme.of(context).textTheme.bodyLarge,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
