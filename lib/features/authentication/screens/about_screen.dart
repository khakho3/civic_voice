import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/maintenance_status_service.dart';
import '../../../widgets/detail_header.dart';
import '../../../widgets/profile_action_row.dart';
import '../../../widgets/profile_section.dart';
import 'about_team_screen.dart';
import 'registration_screen.dart' show openPrivacyNotice, privacyNoticeUrl;

typedef AboutLinkLauncher = Future<bool> Function(Uri uri);
typedef PackageInfoLoader = Future<PackageInfo> Function();

/// Shared app information for every authenticated role: a short hub with
/// what CivicVoice is, where to get help, and a row to Team and thanks.
///
/// The Help rows only show what exists: the support contact a Super Admin
/// set in System Settings, read from the latest status check.
class AboutScreen extends StatefulWidget {
  const AboutScreen({
    super.key,
    this.onBack,
    this.linkLauncher,
    this.packageInfoLoader,
  });

  final VoidCallback? onBack;

  /// Test seams keep platform plugins out of widget tests while production
  /// continues to use [launchUrl] and [PackageInfo.fromPlatform] directly.
  final AboutLinkLauncher? linkLauncher;
  final PackageInfoLoader? packageInfoLoader;

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late final Future<PackageInfo> _packageInfo =
      (widget.packageInfoLoader ?? PackageInfo.fromPlatform)();

  Future<void> _openLink(Uri uri) async {
    var launched = false;
    try {
      launched = await (widget.linkLauncher ?? launchUrl)(uri);
    } catch (_) {
      launched = false;
    }
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this link.')),
      );
    }
  }

  /// In an in-app browser tab, not the external browser (Franz, Dec 22).
  Future<void> _openPrivacyNotice() async {
    final launcher = widget.linkLauncher;
    if (launcher != null) return _openLink(Uri.parse(privacyNoticeUrl));
    var launched = false;
    try {
      launched = await openPrivacyNotice();
    } catch (_) {
      launched = false;
    }
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this link.')),
      );
    }
  }

  Future<void> _reportProblem(String email) async {
    final info = await _packageInfo;
    final body =
        'What happened:\n\nWhat you expected:\n\n'
        'App version: ${info.version} (${info.buildNumber})\n';
    await _openLink(
      Uri(
        scheme: 'mailto',
        path: email,
        query:
            'subject=${Uri.encodeComponent('CivicVoice problem report')}'
            '&body=${Uri.encodeComponent(body)}',
      ),
    );
  }

  void _openTeam() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AboutTeamScreen(
          linkLauncher: widget.linkLauncher,
          onBack: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final colorScheme = theme.colorScheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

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
                    Center(
                      child: Semantics(
                        image: true,
                        label: 'CivicVoice logo',
                        child: Image.asset(
                          AppAssets.logoApp,
                          // 64px, same as web's About logo.
                          width: AppSpacing.xxxxl,
                          height: AppSpacing.xxxxl,
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Semantics(
                      header: true,
                      child: Text(
                        'CivicVoice',
                        textAlign: TextAlign.center,
                        // 24px semibold, same as web's About heading.
                        style: textTheme.headlineMedium?.copyWith(
                          fontWeight: AppFontWeight.semiBold,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'A direct line between citizens and the assemblies that serve them.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Center(
                      child: FutureBuilder<PackageInfo>(
                        future: _packageInfo,
                        builder: (context, snapshot) {
                          final info = snapshot.data;
                          if (info == null) return const SizedBox.shrink();
                          return Container(
                            key: const ValueKey('about-version'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.onSurface.withValues(
                                alpha: 0.06,
                              ),
                              borderRadius: AppRadius.allXl,
                            ),
                            child: Text(
                              'Version ${info.version} (${info.buildNumber})',
                              style: textTheme.labelSmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const _AboutSectionLabel('What it is'),
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      key: const ValueKey('about-what-it-is'),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppSemanticColors.of(context).profileRowSurface,
                        borderRadius: AppComponentRadius.card,
                      ),
                      child: Text(
                        "Built for Ghana's District, Municipal and Metropolitan Assemblies. Every report is judged on its evidence, every citizen's voice counts the same, and officers, maintenance teams and the Ministry work from one shared record.",
                        style: textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const _HowItWorks(),
                    ValueListenableBuilder(
                      valueListenable:
                          MaintenanceStatusService.instance.supportContact,
                      builder: (context, support, _) {
                        if (support == null) return const SizedBox.shrink();
                        final email = support.email, phone = support.phone;
                        return Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.lg),
                          child: ProfileSection(
                            title: 'Help',
                            children: [
                              if (email != null)
                                ProfileActionRow(
                                  icon: AppIcons.email,
                                  label: 'Contact support',
                                  caption: email,
                                  onTap: () => _openLink(
                                    Uri(scheme: 'mailto', path: email),
                                  ),
                                ),
                              if (phone != null)
                                ProfileActionRow(
                                  icon: AppIcons.phone,
                                  label: 'Call support',
                                  caption: phone,
                                  onTap: () => _openLink(
                                    Uri(
                                      scheme: 'tel',
                                      path: phone.replaceAll(
                                        RegExp(r'[^\d+]'),
                                        '',
                                      ),
                                    ),
                                  ),
                                ),
                              if (email != null)
                                ProfileActionRow(
                                  icon: AppIcons.bug,
                                  label: 'Report a problem',
                                  caption: 'Tell us what went wrong in the app',
                                  onTap: () => _reportProblem(email),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    ProfileSection(
                      title: 'More',
                      children: [
                        ProfileActionRow(
                          icon: AppIcons.thanks,
                          label: 'Team and thanks',
                          caption:
                              'The students who built CivicVoice and the people who helped',
                          onTap: _openTeam,
                        ),
                        if (privacyNoticeUrl.isNotEmpty)
                          ProfileActionRow(
                            icon: AppIcons.shield,
                            label: 'Privacy Notice',
                            caption: 'How CivicVoice handles your information',
                            onTap: _openPrivacyNotice,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: DetailHeader(
              title: 'About CivicVoice',
              onBack: widget.onBack,
            ),
          ),
        ],
      ),
    );
  }
}

/// Report, Track, Resolved: the same three steps as the web About page.
/// A column on phones, a row of three when there is room.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  static const _steps = [
    (AppIcons.camera, 'Report', 'Snap a photo and pin where the problem is.'),
    (
      AppIcons.activityLog,
      'Track',
      'Follow it through review, assignment and repair.',
    ),
    (
      AppIcons.statusResolved,
      'Resolved',
      'See the proof when the work is done.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    Widget tile((IconData, String, String) step, {required bool wide}) {
      final (icon, title, text) = step;
      final badge = Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: semantic.actionFill.withValues(alpha: .14),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 20, color: semantic.actionText),
      );
      final copy = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(text, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
        ],
      );
      return Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: semantic.profileRowSurface,
          borderRadius: AppComponentRadius.card,
        ),
        child: wide
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  badge,
                  const SizedBox(height: AppSpacing.sm),
                  copy,
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  badge,
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: copy),
                ],
              ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _AboutSectionLabel('How it works'),
        const SizedBox(height: AppSpacing.sm),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide =
                constraints.maxWidth >= 560 &&
                MediaQuery.textScalerOf(context).scale(1) < 1.5;
            if (!wide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, step) in _steps.indexed) ...[
                    if (index > 0) const SizedBox(height: AppSpacing.sm),
                    tile(step, wide: false),
                  ],
                ],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, step) in _steps.indexed) ...[
                    if (index > 0) const SizedBox(width: AppSpacing.sm),
                    Expanded(child: tile(step, wide: true)),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Section label in the same style as ProfileSection's titles.
class _AboutSectionLabel extends StatelessWidget {
  const _AboutSectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontSize: AppFontSize.bodySmall,
            fontWeight: AppFontWeight.medium,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
