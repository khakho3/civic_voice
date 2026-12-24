import 'package:flutter/material.dart';

import 'dart:async';

import '../core/theme/app_theme.dart';
import 'breathing_dot.dart';
import 'glass_card.dart';
import 'async_action_button.dart';

/// Full-page state message — icon badge + title + message + up to two
/// actions. Shared shape for Empty / Error / Offline / Permission (§19.18)
/// across every module.
///
/// Global (`lib/widgets/`) rather than module-scoped: originally built for
/// the Municipal Officer module as `MunicipalStateMessage`, promoted and
/// renamed here once the Ministry Supervisor module needed the identical
/// pattern — every module shares one state-message treatment, not a
/// per-module reimplementation of it.
///
/// [bordered] wraps the content in an outlined card, as approved for
/// several screens' Error/Offline/Permission states.
class AppStateMessage extends StatelessWidget {
  const AppStateMessage({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.badgeColor,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.primaryActionColor,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.bordered = false,
    this.details,
    this.breathing = false,
  });

  final IconData icon;

  /// Tint for the circular icon badge. Defaults to the neutral secondary
  /// surface when a status color doesn't apply.
  final Color? badgeColor;
  final String title;
  final String? message;
  final String? primaryActionLabel;
  final FutureOr<void> Function()? onPrimaryAction;

  /// Overrides the primary button's fill color — retry-style actions
  /// commonly use [AppColors.error] rather than the default primary blue;
  /// permission/access actions typically stay the default.
  final Color? primaryActionColor;
  final String? secondaryActionLabel;
  final FutureOr<void> Function()? onSecondaryAction;
  final bool bordered;

  /// Optional extra content under the message, such as contact links.
  final Widget? details;

  /// Strong gold rings breathing behind the icon, for work that is going on.
  final bool breathing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = AppSemanticColors.of(context);
    final tint = badgeColor ?? colorScheme.onSurfaceVariant;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (breathing)
          BreathingBadge(icon: icon)
        else
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: AppIconSize.md,
              color: semantic.foregroundFor(tint),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        Text(title, style: textTheme.titleMedium, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.sm),
        if (message != null)
          Text(
            message!,
            style: textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        if (details != null) ...[
          const SizedBox(height: AppSpacing.sm),
          details!,
        ],
        // Main action last: at the bottom of the stack (Franz, Dec 21).
        if (secondaryActionLabel != null) ...[
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: AsyncActionButton(
              label: secondaryActionLabel!,
              kind: AsyncActionKind.outlined,
              onPressed: onSecondaryAction,
            ),
          ),
        ],
        if (primaryActionLabel != null) ...[
          SizedBox(
            height: secondaryActionLabel != null
                ? AppSpacing.sm
                : AppSpacing.lg,
          ),
          SizedBox(
            width: double.infinity,
            child: AsyncActionButton(
              label: primaryActionLabel!,
              style: primaryActionColor == null
                  ? null
                  : FilledButton.styleFrom(
                      backgroundColor: primaryActionColor,
                      foregroundColor: semantic.onFillFor(primaryActionColor!),
                    ),
              onPressed: onPrimaryAction,
            ),
          ),
        ],
      ],
    );

    final padded = Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: content,
    );

    if (!bordered) {
      return Center(child: padded);
    }

    // Every caller renders this inside a full-height Expanded with nothing
    // else competing for the space, so — matching the unbordered path
    // above — it should be vertically centered too; sizing the card to its
    // own content without centering just leaves a large empty gap below it.
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: GlassCard(padding: EdgeInsets.zero, child: padded),
      ),
    );
  }
}
