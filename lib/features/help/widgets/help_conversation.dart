import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../utils/civic_date.dart';
import '../../../widgets/compact_records.dart';
import '../models/help.dart';

/// A request's messages. Ours and theirs differ by side and fill, and each
/// says who wrote it, so colour is never the only sign. [name] is what the
/// sender is called here: "You", or their name on the Help Desk.
class HelpConversation extends StatelessWidget {
  const HelpConversation({
    super.key,
    required this.messages,
    required this.name,
    this.note,
  });

  final List<HelpMessage> messages;
  final String name;

  /// Under one message, such as where its email stands.
  final Widget? Function(HelpMessage message)? note;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, message) in messages.indexed) ...[
          if (index > 0) const SizedBox(height: AppSpacing.sm),
          Align(
            alignment: message.fromStaff
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: .85,
              child: Column(
                crossAxisAlignment: message.fromStaff
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: message.fromStaff
                          ? Color.alphaBlend(
                              semantic.actionFill.withValues(
                                alpha: theme.brightness == Brightness.dark
                                    ? .24
                                    : .12,
                              ),
                              theme.colorScheme.surface,
                            )
                          : semantic.iconBadgeSurface,
                      borderRadius: AppRadius.allLg,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm + AppSpacing.xs,
                      ),
                      child: Text(
                        message.body,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${message.fromStaff ? 'CivicVoice' : name} · '
                    '${formatCivicShortDay(message.createdAt)}, '
                    '${formatCivicClock(message.createdAt)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  ?note?.call(message),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The state as a small tag: waiting asks for attention, answered informs.
CompactTag helpStateTag(HelpRequest request) => CompactTag(
  request.stateLabel,
  tone: switch (request.state) {
    'WAITING' => CompactTone.warning,
    'ANSWERED' => CompactTone.info,
    _ => CompactTone.neutral,
  },
);
