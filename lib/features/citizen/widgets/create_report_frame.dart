import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../widgets/busy_indicator.dart';
import '../../../widgets/info_button.dart';
import '../../../widgets/role_sidebar.dart';
import '../models/report_draft.dart';
import '../screens/citizen_tab_routes.dart';
import 'civic_app_chrome.dart';

/// The page around every Create Report step (Figma 52:201 to 52:301 on
/// phones, 55:931 beside the sidebar): the bar with the step count, four
/// progress bars, the step's heading and one line, and the main action.
class CreateReportFrame extends StatelessWidget {
  const CreateReportFrame({
    super.key,
    required this.step,
    required this.heading,
    required this.line,
    required this.children,
    required this.actionLabel,
    required this.onAction,
    required this.onBack,
    this.info,
    this.note,
    this.closes = false,
    this.busy = false,
    this.busyLabel = 'Loading',
    this.secondary,
    this.onSecondary,
    this.secondaryOutlined = false,
    this.leaving = true,
  });

  final ReportDraftStep step;
  final String heading;
  final String line;
  final InfoButton? info;
  final List<Widget> children;

  /// What goes with the main action, right above it.
  final Widget? note;

  final String actionLabel;
  final VoidCallback? onAction;
  final bool busy;
  final String busyLabel;

  /// Goes one step back, or leaves the flow when [closes] is true.
  final VoidCallback? onBack;
  final bool closes;

  /// The quieter action: Discard draft, or My Reports.
  final String? secondary;
  final VoidCallback? onSecondary;
  final bool secondaryOutlined;

  /// False while a report is being sent, so the sidebar can't leave it.
  final bool leaving;

  /// The form's widest line beside the sidebar.
  static const double formWidth = 720;

  void _go(BuildContext context, int index) {
    if (!leaving) return;
    final route = switch (index) {
      0 => citizenDashboardTabRoute(context),
      1 => citizenReportsTabRoute(context),
      3 => citizenAlertsTabRoute(context),
      4 => citizenProfileTabRoute(context),
      _ => null,
    };
    if (route == null) return;
    Navigator.of(
      context,
    ).pushAndRemoveUntil(route, (route) => index != 0 && route.isFirst);
  }

  @override
  Widget build(BuildContext context) =>
      RoleSidebar.showsFor(context) ? _wide(context) : _phone(context);

  Widget _heading(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Flexible(
              child: Semantics(
                header: true,
                child: Text(heading, style: theme.textTheme.headlineSmall),
              ),
            ),
            ?info,
          ],
        ),
        SizedBox(height: info == null ? AppSpacing.sm : 0),
        Text(
          line,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _primary() => PressScale(
    child: FilledButton(
      onPressed: busy ? null : onAction,
      child: BusyLabel(
        busy: busy,
        busyLabel: busyLabel,
        child: Text(actionLabel),
      ),
    ),
  );

  Widget? _secondary() {
    final label = secondary;
    if (label == null) return null;
    final onPressed = busy ? null : onSecondary;
    return PressScale(
      child: secondaryOutlined
          ? OutlinedButton(onPressed: onPressed, child: Text(label))
          : TextButton(onPressed: onPressed, child: Text(label)),
    );
  }

  Widget _phone(BuildContext context) {
    final theme = Theme.of(context);
    final gutter = MediaQuery.sizeOf(context).width < 360
        ? AppSpacing.sm
        : AppSpacing.md;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SizedBox(
              height: AppDimensions.headerHeight,
              child: Padding(
                padding: EdgeInsets.only(
                  left: gutter - AppSpacing.sm,
                  right: gutter,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: closes ? 'Close' : 'Back',
                      onPressed: onBack,
                      icon: Icon(closes ? AppIcons.close : AppIcons.back),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Report an issue',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _StepCount(step: step),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter),
              child: _StepBars(step: step),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  AppSpacing.lg,
                  gutter,
                  AppSpacing.lg,
                ),
                children: [
                  _heading(context),
                  const SizedBox(height: AppSpacing.md),
                  ...children,
                ],
              ),
            ),
          ],
        ),
      ),
      // The keyboard covers this row instead of squeezing the form.
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(
            top: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: gutter,
              vertical: AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_secondary() case final secondary?) ...[
                  secondary,
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (note case final note?) ...[
                  note,
                  const SizedBox(height: AppSpacing.sm),
                ],
                _primary(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _wide(BuildContext context) {
    // The first step has no Back button under the form, so the bar has one.
    return Scaffold(
      body: CivicNavFrame(
        nav: CivicBottomNav(
          selectedIndex: 0,
          onDestinationSelected: (index) => _go(context, index),
        ),
        child: Column(
          children: [
            CivicTopBar(
              title: 'Report an issue',
              onBack: closes ? onBack : null,
            ),
            Expanded(
              child: WideContent(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.xl,
                  ),
                  children: [
                    Align(
                      alignment: Alignment.topLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: formWidth),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _StepCount(step: step),
                            const SizedBox(height: AppSpacing.sm),
                            _StepBars(step: step),
                            const SizedBox(height: AppSpacing.md),
                            _heading(context),
                            const SizedBox(height: AppSpacing.md),
                            ...children,
                            const SizedBox(height: AppSpacing.lg),
                            if (note case final note?) ...[
                              note,
                              const SizedBox(height: AppSpacing.sm),
                            ],
                            Wrap(
                              alignment: WrapAlignment.end,
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              children: [
                                ?_secondary(),
                                if (!closes)
                                  PressScale(
                                    child: OutlinedButton(
                                      onPressed: onBack,
                                      child: const Text('Back'),
                                    ),
                                  ),
                                _primary(),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepCount extends StatelessWidget {
  const _StepCount({required this.step});

  final ReportDraftStep step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      'Step ${step.index + 1} of ${ReportDraftStep.values.length}',
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

class _StepBars extends StatelessWidget {
  const _StepBars({required this.step});

  final ReportDraftStep step;

  @override
  Widget build(BuildContext context) {
    final fill = AppSemanticColors.of(context).actionFill;
    return ExcludeSemantics(
      child: Row(
        children: [
          for (final item in ReportDraftStep.values) ...[
            if (item.index > 0) const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: AnimatedContainer(
                duration: AppMotion.duration(
                  context,
                  AppMotionDuration.standard,
                ),
                height: AppSpacing.xs,
                decoration: BoxDecoration(
                  color: item.index <= step.index
                      ? fill
                      : fill.withValues(alpha: 0.24),
                  borderRadius: AppRadius.allXs,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A warning or an error inside a step, with its own way out.
class CreateReportNotice extends StatelessWidget {
  const CreateReportNotice({
    super.key,
    required this.icon,
    required this.message,
    this.error = false,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final bool error;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final color = error ? semantic.errorText : semantic.warningText;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: AppRadius.allMd,
          border: Border.all(color: color.withValues(alpha: 0.24)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: AppIconSize.md),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            if (actionLabel != null)
              PressScale(
                child: TextButton(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
