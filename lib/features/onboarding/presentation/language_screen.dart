import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/app_tones.dart';

/// First screen a new user sees. Each language is written in its own script,
/// so it can be found without reading English first.
class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final s = context.s;

    final tags = AppStrings.languageNames.keys.toList()
      // Fully translated languages first; the rest are still selectable but
      // will fall back to English for untranslated keys.
      ..sort((a, b) {
        final aDone = AppStrings.completeLanguages.contains(a) ? 0 : 1;
        final bDone = AppStrings.completeLanguages.contains(b) ? 0 : 1;
        return aDone.compareTo(bDone);
      });

    final currentTag = _tagOf(settings.locale);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg, AppSpacing.xl, AppSpacing.lg, AppSpacing.lg,),
              child: Row(
                children: [
                  Image.asset('assets/branding/app_logo.png',
                      width: 56, height: 56,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      s.chooseLanguage,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                itemCount: tags.length,
                separatorBuilder: (_, __) =>
                    const SizedBox(height: AppSpacing.sm),
                itemBuilder: (context, i) {
                  final tag = tags[i];
                  final isComplete =
                      AppStrings.completeLanguages.contains(tag);
                  final isSelected = tag == currentTag;

                  return Card(
                    color: isSelected
                        ? context.tone.surface(AppTone.brand)
                        : Theme.of(context).cardTheme.color,
                    child: ListTile(
                      shape: const RoundedRectangleBorder(
                          borderRadius: AppRadius.md,),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg, vertical: AppSpacing.sm,),
                      title: Text(
                        AppStrings.languageNames[tag]!,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600,),
                      ),
                      // Saying so plainly is better than letting a Tamil user
                      // discover half the app is in English.
                      subtitle: isComplete
                          ? null
                          : const Text('Translation in progress'),
                      trailing: isSelected
                          ? const Icon(Icons.check_circle,
                              color: AppColors.primary,)
                          : null,
                      onTap: () => controller.setLanguage(tag),
                    ),
                  );
                },
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: FilledButton(
                onPressed: () => context.go(Routes.onboarding),
                child: Text(s.next),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _tagOf(Locale locale) =>
      locale.scriptCode == 'Latn' ? 'hi_Latn' : locale.languageCode;
}
