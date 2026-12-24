import 'package:firebase_core/firebase_core.dart';
import '../../../models/app_role.dart';
import '../../../widgets/notification_inbox_panel.dart';
import 'package:flutter/material.dart';
import '../../../core/widgets/steady_keyboard.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/notification_directory.dart';
import '../../../models/notification_item.dart';
import '../../../services/notification_navigation.dart';
import '../models/civic_report.dart';
import '../../../widgets/notification_list_view.dart';
import '../services/report_crud_service.dart';
import '../widgets/civic_app_chrome.dart';
import 'citizen_tab_routes.dart';
import 'report_tracking_screen.dart';

class CitizenAlertsScreen extends StatelessWidget {
  const CitizenAlertsScreen({super.key});

  static const String routeName = '/citizen/alerts';

  void _openDashboard(BuildContext context) {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _openReports(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      citizenReportsTabRoute(context),
      (route) => route.isFirst,
    );
  }

  /// Opens Create on top of this screen, so its Back returns here.
  void _openCreateReport(BuildContext context) {
    Navigator.of(context).push(citizenCreateReportTabRoute(context));
  }

  void _openProfile(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      citizenProfileTabRoute(context),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final keyboardVisible = SteadyKeyboard.isOpen(context);

    final nav = CivicBottomNav(
      selectedIndex: 3,
      onDestinationSelected: (index) {
        if (index == 0) {
          _openDashboard(context);
        } else if (index == 1) {
          _openReports(context);
        } else if (index == 2) {
          _openCreateReport(context);
        } else if (index == 4) {
          _openProfile(context);
        }
      },
    );
    return Scaffold(
      // See create_report_screen.dart's build() for why this is false and
      // paired with the keyboardVisible-guarded nav below.
      resizeToAvoidBottomInset: false,
      body: CivicNavFrame(
        nav: nav,
        child: Stack(
          children: [
            const CivicPageBody(child: _CitizenAlertsBody()),
            Align(
              alignment: Alignment.topCenter,
              // No onBack — this is a bottom-nav destination (index 3), not a
              // drill-down, matching every other primary tab in the module.
              child: const CivicTopBar(
                title: 'Notifications',
                showNotifications: false,
              ),
            ),
            if (!keyboardVisible)
              Align(alignment: Alignment.bottomCenter, child: nav),
          ],
        ),
      ),
    );
  }
}

/// Content width at which a picked alert's report shows beside the list
/// (2:3), as in the Figma Citizen Alerts desktop frame and web. Same
/// threshold as the other Flutter split screens.
@visibleForTesting
const double citizenAlertsSplitWidth = 880;

class _CitizenAlertsBody extends StatefulWidget {
  const _CitizenAlertsBody();

  @override
  State<_CitizenAlertsBody> createState() => _CitizenAlertsBodyState();
}

class _CitizenAlertsBodyState extends State<_CitizenAlertsBody> {
  String? _selectedReportId;

  void _pushTracking(String reportId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: ReportTrackingScreen.routeName),
        builder: (_) => ReportTrackingScreen(reportId: reportId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= citizenAlertsSplitWidth;
      return AnimatedBuilder(
        animation: Listenable.merge([
          ReportCrudService.instance.reports,
          NotificationDirectory.instance.readIds,
          NotificationDirectory.instance.dismissedIds,
        ]),
        builder: (context, _) {
          final notifications = NotificationDirectory.instance.forCitizen();
          final chromeInset = civicContentPadding(context);
          final listPadding = EdgeInsets.fromLTRB(
            AppSpacing.md,
            chromeInset.top + AppSpacing.lg,
            AppSpacing.md,
            chromeInset.bottom + AppSpacing.lg,
          );
          final live = Firebase.apps.isNotEmpty;

          final Widget list = live
              ? NotificationInboxPanel(
                  role: AppRole.citizen,
                  padding: listPadding,
                  topOffset: chromeInset.top,
                  unreadFilter: true,
                  groupByDay: true,
                  navigate: !wide
                      ? null
                      : (item) async {
                          final id = item.reportId;
                          if (id != null) {
                            setState(() => _selectedReportId = id);
                            return;
                          }
                          final navigator = Navigator.of(context);
                          final destination = await resolveInboxNotification(
                            item,
                            AppRole.citizen,
                          );
                          if (!mounted) return;
                          await navigator.pushNamed(
                            destination.route,
                            arguments: destination.arguments,
                          );
                        },
                )
              : NotificationListView(
                  notifications: notifications,
                  emptyTitle: 'No notifications yet',
                  emptyMessage:
                      'Report updates will appear here after you submit a '
                      'report.',
                  padding: listPadding,
                  onTap: (notification) {
                    final id = notification.referenceId ?? '';
                    if (wide) {
                      setState(() => _selectedReportId = id);
                    } else {
                      _pushTracking(id);
                    }
                  },
                  onClearAll: () => NotificationDirectory.instance.clearAll(
                    notifications.map((n) => n.id),
                  ),
                  onRefresh: ReportCrudService.instance.refresh,
                  topOffset: chromeInset.top,
                  unreadFilter: true,
                  groupFor: citizenAlertDay,
                );
          if (!wide) return list;

          // Before a pick, the local list opens its newest alert; the live
          // inbox waits for a tap because its items load on their own.
          final selectedId =
              _selectedReportId ??
              (live || notifications.isEmpty
                  ? null
                  : notifications.first.referenceId);
          CivicReport? report;
          for (final item in ReportCrudService.instance.reports.value) {
            if (item.id == selectedId) report = item;
          }
          final pane = report != null
              ? ReportTrackingDetails(
                  key: ValueKey('alerts-tracking-pane-${report.id}'),
                  report: report,
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    chromeInset.top + AppSpacing.lg,
                    AppSpacing.md,
                    chromeInset.bottom + AppSpacing.lg,
                  ),
                )
              : Padding(
                  padding: EdgeInsets.only(top: chromeInset.top),
                  child: Center(
                    key: const ValueKey('alerts-tracking-pane-empty'),
                    child: Text(
                      selectedId == null
                          ? 'Pick an update to see its report here.'
                          : 'This report is no longer available.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                    ),
                  ),
                );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 2, child: list),
              Expanded(flex: 3, child: pane),
            ],
          );
        },
      );
    },
  );
}

/// Day heading for a Citizen alert, from its time label: recent labels
/// ("Just now", minutes or hours ago, "Today") are Today, the rest Earlier.
/// Same rule as web #39.
@visibleForTesting
String citizenAlertDay(NotificationItem notification) {
  final label = notification.timeLabel.toLowerCase();
  final recent =
      label.contains('just now') ||
      label.contains('today') ||
      RegExp(
        r'\b(min|mins|minute|minutes|hr|hrs|hour|hours)\b',
      ).hasMatch(label);
  return recent ? 'Today' : 'Earlier';
}
