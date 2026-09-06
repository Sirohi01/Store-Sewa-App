import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_widgets.dart';

const businessTypes = [
  'Kirana Store',
  'Grocery Store',
  'General Store',
  'Vegetable Shop',
  'Fruit Shop',
  'Dairy',
  'Dry Fruits',
  'Sweet Shop',
  'Hardware',
  'Cloth Shop',
  'Wholesale',
  'Other',
];

/// No account, no login, no server. Two required fields and the shop is open.
class StoreSetupScreen extends ConsumerStatefulWidget {
  const StoreSetupScreen({super.key});

  @override
  ConsumerState<StoreSetupScreen> createState() => _StoreSetupScreenState();
}

class _StoreSetupScreenState extends ConsumerState<StoreSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shopName = TextEditingController();
  final _ownerName = TextEditingController();
  final _phone = TextEditingController();

  String _businessType = businessTypes.first;
  bool _addSamples = true;
  bool _saving = false;

  @override
  void dispose() {
    _shopName.dispose();
    _ownerName.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = context.s;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      await ref.read(preferencesProvider).saveShop(
            name: _shopName.text.trim(),
            owner: _ownerName.text.trim(),
            businessType: _businessType,
            phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
          );

      if (_addSamples) {
        await ref.read(productRepositoryProvider).addDemoProducts();
      }

      ref.read(settingsProvider.notifier).refreshShopName();
      if (mounted) context.go(Routes.home);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      // Never surface the raw exception; the shopkeeper can act on this
      // message, not on a stack trace.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.couldNotSaveShopDetails)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.s;

    return Scaffold(
      appBar: AppBar(title: Text(s.shopName)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                child: Row(
                  children: [
                    const ToneIcon(
                      icon: Icons.storefront_rounded,
                      size: 26,
                      padding: AppSpacing.lg,
                    ),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.saveAndContinue,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          Text(
                            s.tagline,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              TextFormField(
                controller: _shopName,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: s.shopName),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? s.shopNameRequired : null,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _ownerName,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: s.ownerName),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? s.ownerNameRequired
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                value: _businessType,
                decoration: InputDecoration(labelText: s.businessType),
                items: [
                  for (final t in businessTypes)
                    DropdownMenuItem(
                      value: t,
                      child: Text(s.businessTypeLabel(t)),
                    ),
                ],
                onChanged: (v) => setState(() => _businessType = v!),
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: s.phoneOptional),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                padding: EdgeInsets.zero,
                child: SwitchListTile(
                  value: _addSamples,
                  onChanged: (v) => setState(() => _addSamples = v),
                  title: Text(s.addSampleProducts),
                  subtitle: Text(s.addSampleProductsHint),
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.md,
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : Text(s.saveAndContinue),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
