import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/detail_header.dart';
import '../../../widgets/profile_section.dart';
import '../../../widgets/app_message.dart';

/// Team and thanks: the students who built CivicVoice and the people who
/// helped, each a row with initials that opens their public page.
class AboutTeamScreen extends StatelessWidget {
  const AboutTeamScreen({super.key, this.onBack, this.linkLauncher});

  final VoidCallback? onBack;
  final Future<bool> Function(Uri uri)? linkLauncher;

  static final List<({String name, String? detail, Uri uri})> team = [
    (
      name: 'Kingsley Anorful',
      detail: null,
      uri: Uri.parse('https://www.linkedin.com/in/kingsley-anorful-9070a3350'),
    ),
    (
      name: 'Amoako Kingsben Ofosu',
      detail: null,
      uri: Uri.parse('https://www.linkedin.com/in/kingsben-amoako-765b23344'),
    ),
    (
      name: 'Abdul Aziz Hassan',
      detail: null,
      uri: Uri.parse('https://www.linkedin.com/in/abdul-aziz-hassan-a2127536b'),
    ),
    (
      name: 'Abdul Latif Osmani Sani',
      detail: null,
      uri: Uri.parse('https://www.linkedin.com/in/latif-sani-05b30b36b'),
    ),
    (
      name: 'Francis Kekeli Afun',
      detail: null,
      uri: Uri.parse(
        'https://www.linkedin.com/in/francis-kekeli-afun-66262634a',
      ),
    ),
  ];

  static final List<({String name, String? detail, Uri uri})> thanks = [
    (
      name: 'Mark Kofi Amoani Mensah',
      detail:
          'Our lecturer, for his guidance and support throughout the project.',
      uri: Uri.parse(
        'https://www.linkedin.com/in/mark-kofi-amoani-mensah-7a7072b1',
      ),
    ),
    (
      name: 'ERA AXIS',
      detail: 'For hosting and supporting CivicVoice.',
      uri: Uri.parse('https://eraaxis.com'),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    Future<void> open(Uri uri) async {
      var launched = false;
      try {
        launched = await (linkLauncher ?? launchUrl)(uri);
      } catch (_) {
        launched = false;
      }
      if (!launched && context.mounted) {
        showAppMessage(
          context,
          'Could not open this link.',
          tone: AppMessageTone.error,
        );
      }
    }

    List<Widget> rows(List<({String name, String? detail, Uri uri})> people) =>
        [
          for (final person in people)
            _PersonRow(
              name: person.name,
              detail: person.detail,
              onTap: () => open(person.uri),
            ),
        ];

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    DetailHeader.topInset(context) + AppSpacing.lg,
                    AppSpacing.md,
                    bottomInset + AppSpacing.xl,
                  ),
                  children: [
                    // On a card under a label, like About's "What it is".
                    ProfileSection(
                      title: 'Who built it',
                      children: [
                        Padding(
                          key: const ValueKey('about-team-intro'),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Text(
                            'CivicVoice was designed and built by Computer '
                            'Engineering students at Ghana Communication '
                            'Technology University (GCTU), as part of our '
                            'Mobile Computing and Mobile App Development '
                            'coursework.',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    ProfileSection(title: 'The team', children: rows(team)),
                    const SizedBox(height: AppSpacing.lg),
                    ProfileSection(
                      title: 'With thanks to',
                      children: rows(thanks),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: DetailHeader(title: 'Team and thanks', onBack: onBack),
          ),
        ],
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.name, required this.onTap, this.detail});

  final String name;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = AppSemanticColors.of(context);
    final initials = name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0])
        .join()
        .toUpperCase();
    return Semantics(
      button: true,
      link: true,
      label: '$name${detail == null ? '' : ', $detail'}, opens in your browser',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: ProfileRowMetrics.minHeight,
          ),
          child: Padding(
            padding: ProfileRowMetrics.padding,
            child: Row(
              children: [
                Container(
                  width: ProfileIconTile.size,
                  height: ProfileIconTile.size,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: semantic.actionFill.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    initials,
                    style: textTheme.labelMedium?.copyWith(
                      color: semantic.actionText,
                      fontWeight: AppFontWeight.semiBold,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(name, style: textTheme.bodyLarge),
                      if (detail != null)
                        Text(
                          detail!,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  AppIcons.externalLink,
                  size: AppIconSize.sm,
                  color: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
