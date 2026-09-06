import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/decimal_x.dart';
import '../../../core/widgets/numeric_keypad.dart';
import '../../../core/providers/app_providers.dart';
import '../../billing/presentation/cart_controller.dart';
import '../../products/domain/product.dart';
import '../../products/presentation/product_edit_screen.dart';
import '../domain/calculator_engine.dart';
import 'calculator_controller.dart';

/// Rupees to quantity, and back. Everything on this screen serves one number.
class CalculatorScreen extends ConsumerStatefulWidget {
  const CalculatorScreen({
    super.key,
    required this.rate,
    required this.productName,
    this.product,
  });

  final Rate rate;
  final String productName;
  final Product? product;

  @override
  ConsumerState<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends ConsumerState<CalculatorScreen> {
  late Rate _rate;
  late String _productName;
  late Product? _product;

  @override
  void initState() {
    super.initState();
    _rate = widget.rate;
    _productName = widget.productName;
    _product = widget.product;
  }

  Future<void> _editProduct() async {
    if (_product == null) return;
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProductEditScreen(existing: _product),
      ),
    );
    if ((saved ?? false) && mounted) {
      final updated =
          await ref.read(productRepositoryProvider).findById(_product!.id);
      if (updated != null && mounted) {
        final registry = ref.read(unitRegistryProvider);
        final newRate = updated.rate(registry);
        setState(() {
          _product = updated;
          _productName = updated.name;
          _rate = newRate;
        });
        ref.read(activeRateProvider.notifier).state = newRate;
        ref.read(calculatorControllerProvider.notifier).clear();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(calculatorControllerProvider);
    final controller = ref.read(calculatorControllerProvider.notifier);
    final s = context.s;

    return Scaffold(
      appBar: AppBar(
        title: Text(_productName),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: Center(
              child: _product != null
                  ? ActionChip(
                      label: Text(
                        _rate.toString(),
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                      ),
                      avatar: const Icon(
                        Icons.edit,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      onPressed: _editProduct,
                      backgroundColor: context.tone.surface(AppTone.brand),
                      side: BorderSide.none,
                    )
                  : Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.md),
                      child: Text(
                        _rate.toString(),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: _ModeToggle(
                mode: state.mode,
                onChanged: controller.setMode,
              ),
            ),

            // The result owns the upper half. Nothing competes with it.
            Expanded(
              flex: 3,
              child: _ResultPanel(
                state: state,
                rate: _rate,
              ),
            ),

            _QuickChips(
              mode: state.mode,
              onSelected: controller.setInput,
            ),

            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: NumericKeypad(
                  onDigit: controller.appendDigit,
                  onDecimal: controller.appendDecimal,
                  onBackspace: controller.backspace,
                  onClear: controller.clear,
                  leftHanded: state.leftHanded,
                  hapticsEnabled: state.hapticsEnabled,
                ),
              ),
            ),

            if (_product != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: FilledButton.icon(
                  onPressed: state.hasResult && state.input.isNotEmpty
                      ? () {
                          ref
                              .read(cartControllerProvider.notifier)
                              .addLooseByAmount(
                                product: _product!,
                                baseQuantity: state.baseQuantity!,
                                amount: Dec.parse(state.input),
                              );
                          Navigator.of(context).pop();
                        }
                      : null,
                  icon: const Icon(Icons.add_shopping_cart_outlined),
                  label: Text(s.addToBill),
                ),
              )
            else
              const SizedBox(height: AppSpacing.sm),
          ],
        ),
      ),
    );
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.mode, required this.onChanged});

  final CalculatorMode mode;
  final ValueChanged<CalculatorMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return SegmentedButton<CalculatorMode>(
      segments: [
        ButtonSegment(
          value: CalculatorMode.amountToQuantity,
          label: Text(s.amountToQuantity),
          icon: const Icon(Icons.currency_rupee),
        ),
        ButtonSegment(
          value: CalculatorMode.quantityToAmount,
          label: Text(s.quantityToAmount),
          icon: const Icon(Icons.scale_outlined),
        ),
      ],
      selected: {mode},
      showSelectedIcon: false,
      onSelectionChanged: (set) => onChanged(set.first),
    );
  }
}

class _ResultPanel extends StatelessWidget {
  const _ResultPanel({required this.state, required this.rate});

  final CalculatorState state;
  final Rate rate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = context.s;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            state.mode == CalculatorMode.amountToQuantity
                ? '${s.enterAmount}  ₹${state.input.isEmpty ? "0" : state.input}'
                : '${s.enterQuantity}  ${state.input.isEmpty ? "0" : state.input}',
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (state.error != null)
            Text(
              state.error!,
              style: theme.textTheme.titleMedium
                  ?.copyWith(color: context.tone.content(AppTone.danger)),
            )
          else
            // FittedBox keeps a long result (12.345 kg) on one line instead of
            // wrapping or overflowing on a small screen.
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  if (state.mode == CalculatorMode.amountToQuantity) ...[
                    Text('${s.give} ', style: theme.textTheme.titleLarge),
                  ],
                  Text(
                    state.headline,
                    style: theme.textTheme.displayLarge,
                  ),
                ],
              ),
            ),
          if (state.detail != null) ...[
            const SizedBox(height: AppSpacing.md),
            _DetailRow(label: s.exact, value: state.detail!.exactText),
            if (!state.detail!.isExact) ...[
              _DetailRow(label: s.rounded, value: state.detail!.roundedText),
              _DetailRow(
                label: s.difference,
                value: state.detail!.differenceText,
                emphasis: true,
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.emphasis = false,
  });

  final String label;
  final String value;
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: theme.textTheme.bodyMedium),
          ),
          Text(
            value,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: emphasis ? FontWeight.w700 : FontWeight.w500,
              color: emphasis ? context.tone.content(AppTone.warning) : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// Quick amounts (₹5–₹200) or quick quantities (100 g – 1 kg), depending on
/// mode. Two taps from opening the screen to a finished calculation.
class _QuickChips extends StatelessWidget {
  const _QuickChips({required this.mode, required this.onSelected});

  final CalculatorMode mode;
  final ValueChanged<String> onSelected;

  static const _amounts = ['5', '10', '20', '25', '50', '100', '200'];
  static const _quantities = ['50', '100', '250', '500', '1000'];

  @override
  Widget build(BuildContext context) {
    final values =
        mode == CalculatorMode.amountToQuantity ? _amounts : _quantities;
    final prefix = mode == CalculatorMode.amountToQuantity ? '₹' : '';

    return SizedBox(
      height:
          AppSpacing.minTapTarget * MediaQuery.textScalerOf(context).scale(1),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        itemCount: values.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (context, i) => ActionChip(
          label: Text(
            '$prefix${values[i]}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          onPressed: () => onSelected(values[i]),
        ),
      ),
    );
  }
}
