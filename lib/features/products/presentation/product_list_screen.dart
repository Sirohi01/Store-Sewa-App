import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../calculator/presentation/calculator_controller.dart';
import '../../calculator/presentation/calculator_screen.dart';
import '../domain/product.dart';
import 'product_edit_screen.dart';

class ProductListScreen extends ConsumerStatefulWidget {
  const ProductListScreen({super.key, this.embedded = false});

  /// True when hosted inside [MainShell], which supplies its own navigation
  /// chrome; false when pushed as its own route.
  final bool embedded;

  @override
  ConsumerState<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends ConsumerState<ProductListScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  /// Debounced so a five-letter search runs one query, not five. At a few
  /// thousand products the difference is visible on a low-end phone.
  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (mounted) setState(() => _query = value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;
    final repo = ref.watch(productRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.products),
        automaticallyImplyLeading: !widget.embedded,
      ),
      floatingActionButton: FloatingActionButton.extended(
        // Every tab in the shell is built at once inside IndexedStack, so two
        // FABs with the default hero tag collide and crash the route. Each
        // needs its own tag.
        heroTag: 'fab_products',
        onPressed: () => _openEditor(),
        icon: const Icon(Icons.add),
        label: const Text('New'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: s.search,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
            ),

            Expanded(
              child: FutureBuilder<List<Product>>(
                // Search hits the indexed searchIndex column, which already
                // contains name, local name, aliases and barcode.
                future: repo.search(_query),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final products = snapshot.data ?? const <Product>[];
                  if (products.isEmpty) {
                    return _EmptyState(
                      title: _query.isEmpty ? s.noProducts : 'No matches',
                      hint: _query.isEmpty
                          ? s.noProductsHint
                          : 'Try a different name or spelling.',
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0,
                        AppSpacing.lg, AppSpacing.xl,),
                    itemCount: products.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final p = products[i];
                      return Card(
                        child: ListTile(
                          shape: const RoundedRectangleBorder(
                              borderRadius: AppRadius.md,),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.lg,
                              vertical: AppSpacing.sm,),
                          title: Text(p.name,
                              style:
                                  Theme.of(context).textTheme.titleMedium,),
                          subtitle:
                              p.localName == null ? null : Text(p.localName!),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '₹${p.sellingPrice}',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  p.isFavorite
                                      ? Icons.star
                                      : Icons.star_border,
                                  color: p.isFavorite
                                      ? context.tone.content(AppTone.warning)
                                      : context.tone.faint,
                                ),
                                onPressed: () async {
                                  await repo.setFavorite(p.id, !p.isFavorite);
                                  if (mounted) setState(() {});
                                },
                              ),
                            ],
                          ),
                          onTap: () => _openCalculator(p),
                          onLongPress: () => _openEditor(p),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openEditor([Product? existing]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProductEditScreen(existing: existing),
      ),
    );
    // The list is a FutureBuilder, so it needs a nudge after a write.
    if ((saved ?? false) && mounted) setState(() {});
  }

  void _openCalculator(Product product) {
    final registry = ref.read(unitRegistryProvider);
    final rate = product.rate(registry);

    ref.read(activeRateProvider.notifier).state = rate;
    ref.read(calculatorControllerProvider.notifier).clear();
    unawaited(ref.read(productRepositoryProvider).markUsed(product.id));

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            CalculatorScreen(
          rate: rate,
          productName: product.name,
          product: product,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, required this.hint});

  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.inventory_2_outlined,
                  size: 56, color: context.tone.faint,),
              const SizedBox(height: AppSpacing.lg),
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.xs),
              Text(hint,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,),
            ],
          ),
        ),
      );
}
