/// Shared finance UI atoms: ledger cards, status pills, avatars, money.
library;

import 'package:flutter/material.dart';

import '../core/money.dart';
import '../l10n/app_localizations.dart';
import '../l10n/localized_text.dart';
import '../theme/app_theme.dart';

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 10),
      child: Row(
        children: <Widget>[
          LocalizedText(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
            ),
          ),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

class MoneyText extends StatelessWidget {
  const MoneyText({
    super.key,
    required this.cents,
    this.size = 28,
    this.color,
    this.weight = FontWeight.w700,
    this.withCurrency = true,
  });

  final int cents;
  final double size;
  final Color? color;
  final FontWeight weight;
  final bool withCurrency;

  @override
  Widget build(BuildContext context) {
    return LocalizedText(
      formatMoney(cents, withCurrency: withCurrency),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTheme.moneyStyle(
        context: context,
        size: size,
        weight: weight,
        color: color,
      ),
    );
  }
}

class MemberAvatar extends StatelessWidget {
  const MemberAvatar({
    super.key,
    required this.initials,
    this.size = 44,
    this.seed,
  });

  final String initials;
  final double size;
  final String? seed;

  static const List<Color> _palette = <Color>[
    Color(0xFF2F7D5B),
    Color(0xFFB7791F),
    Color(0xFFB5472B),
    Color(0xFF4361A8),
    Color(0xFF7A5AA6),
  ];

  @override
  Widget build(BuildContext context) {
    final String key = seed ?? initials;
    final int hash = key.codeUnits.fold<int>(0, (int a, int b) => a + b);
    final Color color = _palette[hash % _palette.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: LocalizedText(
        initials,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.36,
        ),
      ),
    );
  }
}

enum PillTone { paid, pending, late, gold, neutral }

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.tone,
    this.icon,
  });

  final String label;
  final PillTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final (Color background, Color foreground) = switch (tone) {
      PillTone.paid => (
        AppTheme.paidTintFor(context),
        dark ? const Color(0xFF8AE6B8) : AppTheme.forest,
      ),
      PillTone.late => (
        AppTheme.lateTintFor(context),
        dark ? const Color(0xFFFFB4A0) : AppTheme.clay,
      ),
      PillTone.gold => (
        dark ? const Color(0xFF3B2E14) : AppTheme.goldSoft,
        dark ? const Color(0xFFF0CC86) : const Color(0xFF6F4700),
      ),
      PillTone.pending => (
        dark ? const Color(0xFF22382F) : const Color(0xFFEDE8DC),
        dark ? AppTheme.nightMuted : AppTheme.muted,
      ),
      PillTone.neutral => (
        Theme.of(context).colorScheme.surfaceContainerHighest,
        Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 4),
          ],
          LocalizedText(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class ProgressLine extends StatelessWidget {
  const ProgressLine({
    super.key,
    required this.value,
    this.height = 8,
    this.color,
    this.background,
  });

  final double value;
  final double height;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final Color accent = color ?? Theme.of(context).colorScheme.primary;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: height,
        color: accent,
        backgroundColor: background ?? accent.withValues(alpha: 0.14),
      ),
    );
  }
}

class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.tone = PillTone.neutral,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  final PillTone tone;

  @override
  Widget build(BuildContext context) {
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = switch (tone) {
      PillTone.paid => dark ? AppTheme.mint : AppTheme.forest,
      PillTone.late => dark ? const Color(0xFFFFB4A0) : AppTheme.clay,
      PillTone.gold => dark ? const Color(0xFFF0CC86) : AppTheme.gold,
      _ => dark ? AppTheme.nightMuted : AppTheme.muted,
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: dark ? 0.10 : 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: accent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                LocalizedText(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 2),
                LocalizedText(
                  message,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                if (action != null) ...<Widget>[
                  const SizedBox(height: 8),
                  action!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.09),
              shape: BoxShape.circle,
              border: Border.all(color: scheme.primary.withValues(alpha: 0.18)),
            ),
            child: Icon(icon, size: 32, color: scheme.primary),
          ),
          const SizedBox(height: 16),
          LocalizedText(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          LocalizedText(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              height: 1.4,
              fontSize: 13.5,
            ),
          ),
          if (action != null) ...<Widget>[const SizedBox(height: 18), action!],
        ],
      ),
    );
  }
}

/// A compact two-line stat used inside hero cards.
class HeroStat extends StatelessWidget {
  const HeroStat({
    super.key,
    required this.label,
    required this.value,
    this.light = true,
  });

  final String label;
  final String value;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        LocalizedText(
          context.tr(label).toUpperCase(),
          style: TextStyle(
            fontSize: 10,
            letterSpacing: 0.8,
            fontWeight: FontWeight.w600,
            color: light ? Colors.white70 : AppTheme.muted,
          ),
        ),
        const SizedBox(height: 3),
        LocalizedText(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppTheme.displayFont,
            fontFamilyFallback: AppTheme.displayFallback,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: light ? Colors.white : AppTheme.ink,
          ),
        ),
      ],
    );
  }
}
