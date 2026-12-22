import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/account_deletion_section.dart';
import '../../../widgets/detail_header.dart';
import '../../../widgets/profile_field_row.dart';
import '../../../widgets/profile_section.dart';
import '../../../widgets/sign_out_other_devices_section.dart';
import '../models/citizen_profile.dart';
import '../services/profile_crud_service.dart';

/// A citizen's account details: Security first (sign out other devices), and
/// Delete account kept out of the way at the very bottom.
class CitizenAccountScreen extends StatelessWidget {
  const CitizenAccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final service = ProfileCrudService.instance;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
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
                    SignOutOtherDevicesSection(
                      onSignOut: service.signOutOtherDevices,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ValueListenableBuilder<CitizenProfile>(
                      valueListenable: service.profile,
                      builder: (context, profile, _) => ProfileSection(
                        title: 'Signed in with',
                        children: [
                          ProfileFieldRow(
                            label: 'Phone number',
                            value: profile.phone.isEmpty
                                ? 'Not provided'
                                : profile.phone,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      child: Text(
                        'Your phone number is how you sign in to CivicVoice.',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxxl),
                    const Divider(),
                    ValueListenableBuilder<DateTime?>(
                      valueListenable: service.scheduledDeletion,
                      builder: (context, at, _) => AccountDeletionSection(
                        scheduledAt: at,
                        onRequest: service.requestDeletion,
                        onCancel: service.cancelDeletion,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: DetailHeader(
              title: 'Account',
              onBack: () => Navigator.of(context).maybePop(),
            ),
          ),
        ],
      ),
    );
  }
}
