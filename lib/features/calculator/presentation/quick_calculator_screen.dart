import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../billing/presentation/cart_controller.dart';
import '../domain/calculator_engine.dart';
import '../domain/units.dart';
import 'calculator_controller.dart';

class QuickCalculatorScreen extends ConsumerStatefulWidget {
  const QuickCalculatorScreen({super.key});

  @override
  ConsumerState<QuickCalculatorScreen> createState() =>
      _QuickCalculatorScreenState();
}

enum _Direction { amountToQuantity, quantityToAmount }

class _QuickCalculatorScreenState extends ConsumerState<QuickCalculatorScreen> {
  final _rate = TextEditingController();
  final _input = TextEditingController();
  final _nameController = TextEditingController();

  String _rateUnitId = Units.kilogram.id;
  String? _inputUnitId;
  _Direction _direction = _Direction.amountToQuantity;

  @override
  void dispose() {
    _rate.dispose();
    _input.dispose();
    _nameController.dispose();
    super.dispose();
  }

  MeasurementUnit get _rateUnit =>
      ref.read(unitRegistryProvider).require(_rateUnitId);
  MeasurementUnit get _inputUnit => ref
      .read(unitRegistryProvider)
      .require(_inputUnitId ?? Units.baseOf(_rateUnit.dimension).id);

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final engine = ref.watch(calculatorEngineProvider);
    final rounding = ref.watch(settingsProvider).rounding;

    final ratePrice = Dec.tryParse(_rate.text);
    final inputValue = Dec.tryParse(_input.text);

    String headline = '—';
    String? detail;
    String? error;
    Decimal? resultBase;
    Decimal? resultAmount;

    if (ratePrice != null && ratePrice > Decimal.zero && inputValue != null) {
      final rate = Rate(price: ratePrice, unit: _rateUnit);
      try {
        if (_direction == _Direction.amountToQuantity) {
          final r = engine.quantityForAmount(
            amount: inputValue,
            rate: rate,
            roundingMode: rounding,
          );
          headline = r.headline;
          resultBase = r.roundedQuantity * r.displayUnit.factor;
          resultAmount = inputValue;
          if (!r.isExact) {
            detail =
                '${s.exact} ${Dec.trim(r.exactQuantity)} ${r.displayUnit.code}'
                '  ·  ${Dec.trim(r.roundedQuantity)} ${r.displayUnit.code} '
                '${s.pick('की कीमत है', 'is worth')} ₹${Dec.moneyString(r.priceOfRounded)}';
          }
        } else {
          final r = engine.priceForQuantity(
            quantity: inputValue,
            quantityUnit: _inputUnit,
            rate: rate,
            roundingMode: rounding,
          );
          headline = '₹${Dec.moneyString(r.roundedPrice)}';
          resultBase = inputValue * _inputUnit.factor;
          resultAmount = r.roundedPrice;
          if (!r.isExact) {
            detail = '${s.exact} ₹${Dec.moneyString(r.exactPrice)}'
                '  ·  ${s.difference.toLowerCase()} ₹${Dec.moneyString(r.difference)}';
          }
        }
      } on CalculationException catch (e) {
        error = e.message;
      } on IncompatibleUnitException catch (e) {
        error = e.toString();
      }
    }

    final canAdd = resultBase != null && resultAmount != null;

    return Scaffold(
      appBar: AppBar(title: Text(s.quickCalculator)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _rate,
                    autofocus: true,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: s.rate,
                      prefixText: '₹ ',
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  flex: 2,
                  child: _UnitPicker(
                    label: s.per,
                    unit: _rateUnit,
                    onPicked: (u) => setState(() {
                      _rateUnitId = u.id;
                      // Changing dimension invalidates the quantity unit;
                      // clearing it falls back to the new base unit.
                      _inputUnitId = null;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            SegmentedButton<_Direction>(
              segments: [
                ButtonSegment(
                  value: _Direction.amountToQuantity,
                  label: Text(s.pick('₹ → मात्रा', '₹ → qty')),
                ),
                ButtonSegment(
                  value: _Direction.quantityToAmount,
                  label: Text(s.pick('मात्रा → ₹', 'qty → ₹')),
                ),
              ],
              selected: {_direction},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() {
                _direction = v.first;
                _input.clear();
              }),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _input,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: _direction == _Direction.amountToQuantity
                          ? s.customerWants
                          : s.quantity,
                      prefixText: _direction == _Direction.amountToQuantity
                          ? '₹ '
                          : null,
                    ),
                  ),
                ),
                if (_direction == _Direction.quantityToAmount) ...[
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: _UnitPicker(
                      label: s.unit,
                      unit: _inputUnit,
                      dimension: _rateUnit.dimension,
                      onPicked: (u) => setState(() => _inputUnitId = u.id),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final value in _direction == _Direction.amountToQuantity
                    ? const ['5', '10', '20', '50', '100', '200']
                    : const ['0.25', '0.5', '1', '2', '5'])
                  ActionChip(
                    label: Text(
                      _direction == _Direction.amountToQuantity
                          ? '₹$value'
                          : value,
                    ),
                    onPressed: () => setState(() => _input.text = value),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.xl),
              decoration: BoxDecoration(
                color: error != null
                    ? context.tone.surface(AppTone.danger)
                    : context.tone.surface(AppTone.brand),
                borderRadius: AppRadius.lg,
              ),
              child: Column(
                children: [
                  if (error != null)
                    Text(
                      error,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: context.tone.content(AppTone.danger),
                      ),
                    )
                  else ...[
                    Text(
                      _direction == _Direction.amountToQuantity
                          ? s.give
                          : s.charge,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    FittedBox(
                      child: Text(
                        headline,
                        style: Theme.of(context)
                            .textTheme
                            .displayLarge
                            ?.copyWith(color: AppColors.primary),
                      ),
                    ),
                    if (detail != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        detail,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            OutlinedButton.icon(
              onPressed:
                  canAdd ? () => _addToBill(resultBase!, resultAmount!) : null,
              icon: const Icon(Icons.add_shopping_cart_outlined),
              label: Text(s.addToBill),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              s.addToBillOneOffHint,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addToBill(Decimal baseQuantity, Decimal amount) async {
    final s = context.s;
    _nameController.text = '';

    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.nameThisItem),
        content: TextField(
          controller: _nameController,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(hintText: s.egLooseSugar),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              ctx,
              _nameController.text.trim().isEmpty
                  ? s.item
                  : _nameController.text.trim(),
            ),
            child: Text(s.add),
          ),
        ],
      ),
    );

    if (name == null || !mounted) return;

    ref.read(cartControllerProvider.notifier).addQuickItem(
          name: name,
          baseQuantity: baseQuantity,
          amount: amount,
          displayUnit: _direction == _Direction.amountToQuantity
              ? Units.baseOf(_rateUnit.dimension)
              : _inputUnit,
        );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(s.itemAddedToBill(name))),
    );
  }
}

class _UnitPicker extends ConsumerWidget {
  const _UnitPicker({
    required this.label,
    required this.unit,
    required this.onPicked,
    this.dimension,
  });

  final String label;
  final MeasurementUnit unit;
  final ValueChanged<MeasurementUnit> onPicked;

  /// When set, only units of this dimension are offered — a quantity cannot
  /// be in litres if the rate is per kilogram.
  final UnitDimension? dimension;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return InkWell(
      borderRadius: AppRadius.md,
      onTap: () => _pick(context, ref),
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              unit.code,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final s = context.s;
    final registry = ref.read(unitRegistryProvider);
    var showing = dimension ?? unit.dimension;

    final picked = await showModalBottomSheet<MeasurementUnit>(
      context: context,
      builder: (ctx) => SafeArea(
        child: StatefulBuilder(
          builder: (ctx, setSheetState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dimension == null)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: SegmentedButton<UnitDimension>(
                    segments: [
                      ButtonSegment(
                        value: UnitDimension.weight,
                        label: Text(s.pick('वज़न', 'Wt')),
                      ),
                      ButtonSegment(
                        value: UnitDimension.volume,
                        label: Text(s.pick('आयतन', 'Vol')),
                      ),
                      ButtonSegment(
                        value: UnitDimension.count,
                        label: Text(s.pick('गिनती', 'Count')),
                      ),
                      ButtonSegment(
                        value: UnitDimension.length,
                        label: Text(s.pick('लंबाई', 'Len')),
                      ),
                    ],
                    selected: {showing},
                    showSelectedIcon: false,
                    onSelectionChanged: (v) =>
                        setSheetState(() => showing = v.first),
                  ),
                ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final u in registry.forDimension(showing))
                      ListTile(
                        title: Text(u.code),
                        trailing: u.id == unit.id
                            ? const Icon(
                                Icons.check,
                                color: AppColors.primary,
                              )
                            : null,
                        onTap: () => Navigator.pop(ctx, u),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (picked != null) onPicked(picked);
  }
}
