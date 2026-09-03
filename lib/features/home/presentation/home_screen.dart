import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../calculator/presentation/calculator_screen.dart';
import '../../calculator/presentation/quick_calculator_screen.dart';
import '../../products/domain/product.dart';

final favoriteProductsProvider = StreamProvider<List<Product>>(
  (ref) => ref.watch(productRepositoryProvider).watchFavorites(),
);

final recentProductsProvider = StreamProvider<List<Product>>(
  (ref) => ref.watch(productRepositoryProvider).watchRecent(limit: 8),
);

final allProductsProvider = StreamProvider<List<Product>>(
  (ref) => ref.watch(productRepositoryProvider).watchActive(),
);

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;
    final settings = ref.watch(settingsProvider);
    final favorites = ref.watch(favoriteProductsProvider);
    final recents = ref.watch(recentProductsProvider);
    final all = ref.watch(allProductsProvider);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _greeting(),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          Text(
                            settings.shopName.isEmpty
                                ? s.appName
                                : settings.shopName,
                            style: Theme.of(context).textTheme.titleLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Image.asset(
                      'assets/branding/app_logo.png',
                      width: 46,
                      height: 46,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),

            // The calculator is the reason the app is open. It sits above
            // everything else and needs one tap to reach.
            SliverToBoxAdapter(
              child: _CalculatorPrompt(
                onTap: () => _pickProduct(context, ref),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  0,
                ),
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const QuickCalculatorScreen(),
                    ),
                  ),
                  icon: const Icon(Icons.bolt_outlined),
                  label: const Text('Quick calculator — no product needed'),
                ),
              ),
            ),

            _ProductStrip(
              title: 'Favourites',
              async: favorites,
              emptyHint: 'Long-press a product to add it here.',
              onTap: (p) => _openCalculator(context, ref, p),
            ),

            _ProductStrip(
              title: 'Recent',
              async: recents,
              emptyHint: null,
              onTap: (p) => _openCalculator(context, ref, p),
            ),

            all.maybeWhen(
              data: (products) => products.isEmpty
                  ? SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        child: Column(
                          children: [
                            Icon(
                              Icons.inventory_2_outlined,
                              size: 52,
                              color: context.tone.faint,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              s.noProducts,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              s.noProductsHint,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SliverToBoxAdapter(child: SizedBox.shrink()),
              orElse: () => const SliverToBoxAdapter(child: SizedBox.shrink()),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
          ],
        ),
      ),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Suprabhat';
    if (hour < 17) return 'Namaste';
    return 'Shubh Sandhya';
  }

  Future<void> _pickProduct(BuildContext context, WidgetRef ref) async {
    final products = await ref.read(productRepositoryProvider).search('');
    if (!context.mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        builder: (_, scrollController) => ListView.builder(
          controller: scrollController,
          itemCount: products.length,
          itemBuilder: (_, i) => ListTile(
            title: Text(products[i].name),
            subtitle: products[i].localName == null
                ? null
                : Text(products[i].localName!),
            trailing: const Text('₹${products[i].sellingPrice}'),
            onTap: () {
              Navigator.pop(sheetContext);
              _openCalculator(context, ref, products[i]);
            },
          ),
        ),
      ),
    );
  }

  void _openCalculator(BuildContext context, WidgetRef ref, Product product) {
    final registry = ref.read(unitRegistryProvider);
    final rate = product.rate(registry);

    ref.read(activeRateProvider.notifier).state = rate;
    ref.read(calculatorControllerProvider.notifier).clear();
    unawaited(ref.read(productRepositoryProvider).markUsed(product.id));

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CalculatorScreen(
          rate: rate,
          productName: product.name,
          product: product,
        ),
      ),
    );
  }
}

class _CalculatorPrompt extends StatelessWidget {
  const _CalculatorPrompt({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Material(
        color: AppColors.primary,
        borderRadius: AppRadius.lg,
        child: InkWell(
          borderRadius: AppRadius.lg,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Row(
              children: [
                const Icon(
                  Icons.calculate_outlined,
                  color: Colors.white,
                  size: 34,
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.amountToQuantity,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        s.selectProduct,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductStrip extends StatelessWidget {
  const _ProductStrip({
    required this.title,
    required this.async,
    required this.onTap,
    this.emptyHint,
  });

  final String title;
  final AsyncValue<List<Product>> async;
  final ValueChanged<Product> onTap;
  final String? emptyHint;

  @override
  Widget build(BuildContext context) {
    return async.maybeWhen(
      data: (products) {
        if (products.isEmpty && emptyHint == null) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }
        return SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xl,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              if (products.isEmpty)
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  child: Text(
                    emptyHint!,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                )
              else
                SizedBox(
                  // Scales with the user's text size. A fixed height clips the
                  // price line entirely at Extra Large, which is exactly the
                  // setting an older shopkeeper turns on.
                  height: 92 * MediaQuery.textScalerOf(context).scale(1),
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                    ),
                    itemCount: products.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (_, i) => _ProductChip(
                      product: products[i],
                      onTap: () => onTap(products[i]),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
      orElse: () => const SliverToBoxAdapter(child: SizedBox.shrink()),
    );
  }
}

class _ProductChip extends StatelessWidget {
  const _ProductChip({required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardTheme.color,
      borderRadius: AppRadius.md,
      child: InkWell(
        borderRadius: AppRadius.md,
        onTap: onTap,
        child: Container(
          width: 132,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: AppRadius.md,
            border: Border.all(color: Theme.of(context).dividerColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                '₹${product.sellingPrice}',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
