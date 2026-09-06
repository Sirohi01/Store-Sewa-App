import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';
import '../theme/app_tones.dart';

/// The shared look of the app: soft, lifted surfaces instead of hairline
/// boxes, tinted tone circles for icons, and one consistent page gutter.
///
/// Screens compose these rather than hand-rolling Containers, so a change to
/// the app's visual language happens in one file instead of forty-three.

/// A lifted card. Replaces bare [Card] where the surface should read as
/// floating above the page rather than boxed in by a border.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.color,
    this.borderRadius = AppRadius.md,
    this.raised = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final BorderRadius borderRadius;

  /// A stronger shadow, for the one card on a screen that leads.
  final bool raised;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = color ?? Theme.of(context).cardTheme.color;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: borderRadius,
        boxShadow: raised ? AppShadows.raised(isDark) : AppShadows.card(isDark),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: borderRadius,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Section label above a group of content. `action` is the optional
/// right-aligned "See all" style affordance.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.action,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.page,
      AppSpacing.xl,
      AppSpacing.page,
      AppSpacing.sm,
    ),
  });

  final String title;
  final Widget? action;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Row(
          children: [
            Expanded(
              child: Text(
                title.toUpperCase(),
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            if (action != null) action!,
          ],
        ),
      );
}

/// An icon inside a tone-tinted circle. The app's single most repeated
/// visual motif — quick actions, list rows, banners and empty states all
/// use it so the language stays consistent.
class ToneIcon extends StatelessWidget {
  const ToneIcon({
    super.key,
    required this.icon,
    this.tone = AppTone.brand,
    this.size = 22,
    this.padding = AppSpacing.md,
  });

  final IconData icon;
  final AppTone tone;
  final double size;
  final double padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
          color: context.tone.surface(tone),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: size, color: context.tone.content(tone)),
      );
}

/// Small capsule badge for a count, status or tag.
class TonePill extends StatelessWidget {
  const TonePill({
    super.key,
    required this.label,
    this.tone = AppTone.brand,
    this.icon,
  });

  final String label;
  final AppTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 5,
        ),
        decoration: BoxDecoration(
          color: context.tone.surface(tone),
          borderRadius: AppRadius.pill,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: context.tone.content(tone)),
              const SizedBox(width: AppSpacing.xs),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: context.tone.content(tone),
              ),
            ),
          ],
        ),
      );
}

/// A tappable row: tinted icon, title, optional subtitle, chevron.
/// The standard navigation row across settings, tools and hub screens.
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.tone = AppTone.brand,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final AppTone tone;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        borderRadius: AppRadius.md,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          child: Row(
            children: [
              ToneIcon(
                icon: icon,
                tone: tone,
                size: 20,
                padding: AppSpacing.sm,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          subtitle!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null)
                trailing!
              else if (onTap != null)
                Icon(Icons.chevron_right, color: context.tone.faint),
            ],
          ),
        ),
      );
}

/// Groups [AppListRow]s into one lifted card with hairline separators.
class AppRowGroup extends StatelessWidget {
  const AppRowGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              children[i],
              if (i != children.length - 1)
                Padding(
                  padding:
                      const EdgeInsets.only(left: 60, right: AppSpacing.md),
                  child: Divider(
                    height: 1,
                    color: Theme.of(context).dividerColor,
                  ),
                ),
            ],
          ],
        ),
      );
}

/// Full-width tinted callout — low stock warnings, offers, tips.
class AppBanner extends StatelessWidget {
  const AppBanner({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.tone = AppTone.brand,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final AppTone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = context.tone.content(tone);

    return Material(
      color: context.tone.surface(tone),
      borderRadius: AppRadius.md,
      child: InkWell(
        borderRadius: AppRadius.md,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Icon(icon, color: content),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: content,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right, size: 20, color: content),
            ],
          ),
        ),
      ),
    );
  }
}

/// The one empty state used everywhere: tinted icon, what's missing, what
/// to do about it, and optionally the button that does it.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.hint,
    this.action,
    this.tone = AppTone.brand,
  });

  final IconData icon;
  final String title;
  final String? hint;
  final Widget? action;
  final AppTone tone;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ToneIcon(
                icon: icon,
                tone: tone,
                size: 34,
                padding: AppSpacing.xl,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (hint != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  hint!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              if (action != null) ...[
                const SizedBox(height: AppSpacing.xl),
                action!,
              ],
            ],
          ),
        ),
      );
}

/// Gradient masthead used at the top of the primary screens.
class GradientHeader extends StatelessWidget {
  const GradientHeader({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.lg,
      AppSpacing.lg,
      AppSpacing.lg,
    ),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        gradient: isDark ? AppGradients.brandDark : AppGradients.brand,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(28),
        ),
      ),
      child: child,
    );
  }
}

/// Placeholder block shown while a figure loads, so cards don't jump.
class AppSkeleton extends StatelessWidget {
  const AppSkeleton({super.key, this.width = 70, this.height = 22});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: context.tone.faint.withValues(alpha: 0.18),
          borderRadius: AppRadius.sm,
        ),
      );
}
