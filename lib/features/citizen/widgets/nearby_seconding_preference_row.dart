import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/app_cache_service.dart';
import '../../../services/nearby_reports_preference.dart';
import '../../../widgets/info_button.dart';
import '../../../widgets/profile_preference_row.dart';

/// Citizen-only Nearby Reports preference (P03): leading location icon,
/// switch, and the shared info button. It only controls whether the
/// dashboard offers one nearby report to confirm — no background location
/// tracking is promised or performed. The choice belongs to the account, so
/// web follows it too.
class NearbySecondingPreferenceRow extends StatefulWidget {
  const NearbySecondingPreferenceRow({super.key});

  @override
  State<NearbySecondingPreferenceRow> createState() =>
      _NearbySecondingPreferenceRowState();
}

class _NearbySecondingPreferenceRowState
    extends State<NearbySecondingPreferenceRow> {
  final _enabled = AppCacheService.instance.nearbyReportsEnabled;

  @override
  void initState() {
    super.initState();
    unawaited(NearbyReportsPreference.instance.sync());
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: _enabled,
    builder: (context, enabled, _) => _row(enabled),
  );

  Widget _row(bool enabled) {
    return ProfileSwitchRow(
      icon: AppIcons.location,
      label: 'Nearby Reports',
      value: enabled,
      onChanged: NearbyReportsPreference.instance.setEnabled,
      labelTrailing: const InfoButton(
        title: 'Nearby Reports',
        message:
            'Shows open reports near you on Home, so you can confirm them. '
            'Your location is read when Home opens and when you check, never '
            'in the background.',
        items: [
          'When you send a report, we always check for the same issue near its '
              'pin. That uses the pin, not your location.',
        ],
      ),
    );
  }
}
