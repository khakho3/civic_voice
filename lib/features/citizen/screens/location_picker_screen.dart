import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/theme/app_map_style.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../widgets/role_sidebar.dart';
import '../controllers/location_picker_controller.dart';
import '../models/location.dart';
import '../models/report_draft.dart';
import '../services/location_service.dart';
import '../widgets/create_report_frame.dart';
import '../widgets/location_picker_chrome.dart';

/// Create Report step 2 (Figma 52:228): the pin stays in the middle and the
/// map moves under it. Continue takes the pin.
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({
    super.key,
    required this.picker,
    required this.onContinue,
    required this.onBack,
  });

  /// Kept by the page, so going back and forth keeps the pin.
  final LocationPickerController picker;
  final ValueChanged<Location> onContinue;
  final VoidCallback onBack;

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  LocationPickerController get _picker => widget.picker;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _picker.initializing) _picker.initialize();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  /// Back from the phone's settings: try the position again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_picker.initializing &&
        !_picker.resolvingAddress &&
        _picker.selectedLocation == null) {
      _picker.useCurrentLocation();
    }
  }

  Future<void> _continue() async {
    final location = await _picker.confirmSelection();
    if (mounted && location != null) widget.onContinue(location);
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _picker, builder: (context, _) => _step());

  Widget _step() {
    final theme = Theme.of(context);
    final wide = RoleSidebar.showsFor(context);
    final screen = MediaQuery.sizeOf(context).height;
    final busy = _picker.resolvingAddress || _picker.initializing;
    final status = busy ? null : _picker.statusMessage;
    final searchWarning = _picker.mapConfigurationWarning;
    return CreateReportFrame(
      step: ReportDraftStep.place,
      heading: 'Where is it?',
      line: 'Move the map or use your location.',
      onBack: widget.onBack,
      actionLabel: 'Continue',
      onAction: _picker.canConfirm ? _continue : null,
      children: [
        LocationPickerSearchField(
          controller: _search,
          onChanged: _picker.search,
          searching: _picker.searching,
        ),
        if (_picker.suggestions.isNotEmpty) _suggestions(theme),
        // Above the map, so the way out is never under the button.
        for (final message in [?status, ?searchWarning]) ...[
          const SizedBox(height: AppSpacing.sm),
          CreateReportNotice(
            icon: AppIcons.warning,
            message: message,
            actionLabel: message == status
                ? switch (_picker.accessStatus) {
                    LocationAccessStatus.gpsDisabled => 'Turn on',
                    LocationAccessStatus.permissionDenied => 'Allow',
                    LocationAccessStatus.permissionDeniedForever => 'Settings',
                    _ => null,
                  }
                : null,
            onAction: _picker.openSettingsForCurrentState,
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        Container(
          height: (screen * (wide ? 0.4 : 0.38)).clamp(200.0, 420.0),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            borderRadius: AppRadius.allMd,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Listener(
                onPointerMove: (_) {
                  FocusScope.of(context).unfocus();
                  _picker.beginMapGesture();
                },
                child: GoogleMap(
                  style: AppMapStyle.of(context),
                  initialCameraPosition: _picker.initialCameraPosition,
                  onMapCreated: _picker.attachMap,
                  onCameraMove: _picker.onCameraMove,
                  onCameraMoveStarted: _picker.onCameraMoveStarted,
                  onCameraIdle: _picker.onCameraIdle,
                  // The page scrolls, so the map must win its own drags.
                  gestureRecognizers: {
                    Factory<OneSequenceGestureRecognizer>(
                      EagerGestureRecognizer.new,
                    ),
                  },
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  compassEnabled: false,
                  mapToolbarEnabled: false,
                  buildingsEnabled: true,
                  trafficEnabled: false,
                ),
              ),
              const _CenterPin(),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _SelectedPlace(picker: _picker, busy: busy),
        Align(
          alignment: Alignment.centerLeft,
          child: PressScale(
            child: TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              ),
              onPressed: busy ? null : _picker.useCurrentLocation,
              icon: const Icon(AppIcons.map, size: AppIconSize.md),
              label: const Text('Use my location'),
            ),
          ),
        ),
      ],
    );
  }

  Widget _suggestions(ThemeData theme) => Card(
    margin: const EdgeInsets.only(top: AppSpacing.xs),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final suggestion in _picker.suggestions)
          ListTile(
            leading: const Icon(AppIcons.location),
            title: Text(
              suggestion.mainText ?? suggestion.description,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: suggestion.secondaryText == null
                ? null
                : Text(
                    suggestion.secondaryText!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
            onTap: () {
              _search.text = suggestion.description;
              FocusScope.of(context).unfocus();
              _picker.selectSuggestion(suggestion);
            },
          ),
      ],
    ),
  );
}

class _SelectedPlace extends StatelessWidget {
  const _SelectedPlace({required this.picker, required this.busy});

  final LocationPickerController picker;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final location = picker.selectedLocation;
    final accuracy = picker.accuracyMeters;
    final area = [
      location?.locality ?? '',
      location?.administrativeArea ?? '',
    ].firstWhere((name) => name.trim().isNotEmpty, orElse: () => '');
    final detail = [
      if (area.isNotEmpty) area,
      if (accuracy != null) 'within ${accuracy.ceil()} m',
    ].join(' · ');
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: AppRadius.allMd,
      ),
      child: busy
          ? Align(
              alignment: Alignment.centerLeft,
              child: LocationPickerBusyStatus(
                message: picker.statusMessage ?? 'Finding address...',
              ),
            )
          : Row(
              children: [
                Icon(
                  AppIcons.location,
                  size: AppIconSize.md,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        location?.formattedAddress ?? 'No place picked yet',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                      if (location != null && detail.isNotEmpty)
                        Text(
                          detail,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      if (location?.assembly case final assembly?)
                        Text(
                          assembly.isEmpty
                              ? 'No assembly in Ghana covers this place. '
                                    'Check the pin.'
                              : 'Assembly: $assembly',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _CenterPin extends StatelessWidget {
  const _CenterPin();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Center(
      // The pin's tip marks the spot, not its middle.
      child: FractionalTranslation(
        translation: const Offset(0, -0.5),
        child: Icon(
          AppIcons.location,
          size: AppIconSize.xl,
          color: AppSemanticColors.of(context).actionText,
        ),
      ),
    ),
  );
}
