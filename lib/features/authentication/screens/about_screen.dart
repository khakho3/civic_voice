import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/maintenance_status_service.dart';
import '../../../widgets/detail_header.dart';
import '../../../widgets/profile_action_row.dart';
import '../../../widgets/profile_section.dart';
import 'about_team_screen.dart';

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
                          width: 80,
                          height: 80,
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
                        style: textTheme.headlineSmall?.copyWith(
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
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      "CivicVoice is a civic issue reporting platform for Ghana's District, Municipal and Metropolitan Assemblies. Citizens report public infrastructure problems such as potholes, broken streetlights and damaged facilities, then follow each one through review, assignment and resolution.",
                      style: textTheme.bodyLarge,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      "Every report is judged on verifiable evidence, not opinion, and every citizen's voice carries the same weight. Municipal Officers, Maintenance Teams and Ministry oversight all work from the same transparent record, so accountability is visible, not just promised.",
                      style: textTheme.bodyLarge,
                    ),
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
                      title: 'Who made it',
                      children: [
                        ProfileActionRow(
                          icon: AppIcons.thanks,
                          label: 'Team and thanks',
                          caption:
                              'The students who built CivicVoice and the people who helped',
                          onTap: _openTeam,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    FutureBuilder<PackageInfo>(
                      future: _packageInfo,
                      builder: (context, snapshot) {
                        final info = snapshot.data;
                        if (info == null) return const SizedBox.shrink();
                        return Text(
                          'Version ${info.version} (${info.buildNumber})',
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        );
                      },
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
