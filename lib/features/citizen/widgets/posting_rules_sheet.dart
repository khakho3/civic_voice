import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../widgets/civic_bottom_sheet.dart';
import '../models/posting_rules.dart';

Future<void> showPostingRules(BuildContext context) =>
    showCivicBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _PostingRulesSheet(),
    );

class _PostingRulesSheet extends StatelessWidget {
  const _PostingRulesSheet();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('Posting rules', style: text.titleLarge),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final rule in postingRules)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: SizedBox(
                      width: AppSpacing.md,
                      child: Text('•', style: text.bodyLarge),
                    ),
                  ),
                  Expanded(child: Text(rule, style: text.bodyLarge)),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Text(postingRulesBroken, style: text.bodyLarge),
          const SizedBox(height: AppSpacing.lg),
          PressScale(
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Above Send report: sending is agreeing, for guests too, who never see the
/// sign-up form.
class PostingRulesAgreement extends StatefulWidget {
  const PostingRulesAgreement({super.key});

  @override
  State<PostingRulesAgreement> createState() => _PostingRulesAgreementState();
}

class _PostingRulesAgreementState extends State<PostingRulesAgreement> {
  late final _tap = TapGestureRecognizer()
    ..onTap = () => showPostingRules(context);

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text.rich(
      TextSpan(
        children: [
          const TextSpan(text: 'By sending, you agree to the '),
          TextSpan(
            text: 'posting rules',
            recognizer: _tap,
            style: TextStyle(
              color: AppSemanticColors.of(context).actionText,
              decoration: TextDecoration.underline,
            ),
          ),
          const TextSpan(text: '.'),
        ],
      ),
      textAlign: TextAlign.center,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
