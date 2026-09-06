import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/safe_dispose.dart';
import '../../../core/widgets/app_widgets.dart';
import 'check_balance_screen.dart';
import 'rate_list_screen.dart';
import 'todays_offer_screen.dart';

/// Hub for the things a customer can be handed the phone to do themselves —
/// browsing prices, checking their own khata balance, seeing today's offer.
/// Nothing reachable from here can edit shop data.
class CustomerCornerScreen extends ConsumerWidget {
  const CustomerCornerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.s;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.customerCorner),
        actions: [
          IconButton(
            tooltip: s.setTodaysOffer,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _editOffer(context, ref),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            AppCard(
              padding: EdgeInsets.zero,
              color: context.tone.surface(AppTone.brand),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Text(s.customerCornerHint),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            _Tile(
              icon: Icons.sell_outlined,
              title: s.rateList,
              subtitle: s.rateListHint,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const RateListScreen()),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _Tile(
              icon: Icons.account_balance_wallet_outlined,
              title: s.checkMyBalance,
              subtitle: s.checkMyBalanceHint,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CheckBalanceScreen(),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _Tile(
              icon: Icons.local_offer_outlined,
              title: s.todaysOffer,
              subtitle: s.todaysOfferHint,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const TodaysOfferScreen(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editOffer(BuildContext context, WidgetRef ref) async {
    final s = context.s;
    final controller = TextEditingController(
      text: ref.read(preferencesProvider).todaysOffer ?? '',
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.setTodaysOffer),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: InputDecoration(hintText: s.todaysOfferPlaceholder),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.save),
          ),
        ],
      ),
    );

    if (saved ?? false) {
      await ref.read(preferencesProvider).setTodaysOffer(controller.text);
    }
    disposeAfterClose([controller]);
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          leading: Icon(icon, color: AppColors.primary, size: 32),
          title: Text(title, style: Theme.of(context).textTheme.titleMedium),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
}
