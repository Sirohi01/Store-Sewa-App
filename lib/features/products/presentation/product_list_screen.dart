import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/widgets/app_widgets.dart';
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
        label: Text(s.newLabel),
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
                      title: _query.isEmpty ? s.noProducts : s.noMatches,
                      hint: _query.isEmpty
                          ? s.noProductsHint
                          : s.tryDifferentSpelling,
                    );
                  }

                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.page,
                      0,
                      AppSpacing.page,
                      AppSpacing.xxl,
                    ),
                    itemCount: products.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, i) {
                      final p = products[i];
                      return AppCard(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.sm,
                          AppSpacing.sm,
                          AppSpacing.sm,
                        ),
                        onTap: () => _openCalculator(p),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.name,
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  if (p.localName != null)
                                    Text(
                                      p.localName!,
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            TonePill(label: '₹${p.sellingPrice}'),
                            IconButton(
                              tooltip: s.favourites,
                              icon: Icon(
                                p.isFavorite ? Icons.star : Icons.star_border,
                                color: p.isFavorite
                                    ? context.tone.content(AppTone.warning)
                                    : context.tone.faint,
                              ),
                              onPressed: () async {
                                await repo.setFavorite(p.id, !p.isFavorite);
                                if (mounted) setState(() {});
                              },
                            ),
                            IconButton(
                              tooltip: s.editProduct,
                              icon: Icon(
                                Icons.edit_outlined,
                                color: context.tone.faint,
                              ),
                              onPressed: () => _openEditor(p),
                            ),
                          ],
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
        builder: (_) => CalculatorScreen(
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
  Widget build(BuildContext context) => AppEmptyState(
        icon: Icons.inventory_2_outlined,
        title: title,
        hint: hint,
      );
}
