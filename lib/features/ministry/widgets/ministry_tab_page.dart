import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/collapsible_list_header.dart';
import '../../../widgets/report_rows.dart';
import '../../../widgets/role_sidebar.dart';
import 'ministry_scaffold.dart';
import '../../../widgets/service_problem_view.dart';
import '../../../services/service_reach.dart';

/// What the national records are doing.
enum MinistryPageState { loading, loaded, offline, error, unauthorized }

/// The message for every state but loading and loaded. [noun] is what could
/// not be loaded, such as "analytics".
Widget ministryStateMessage(
  MinistryPageState state, {
  required String noun,
  FutureOr<void> Function()? onRetry,
}) => switch (state) {
  MinistryPageState.unauthorized => const AppStateMessage(
    icon: AppIcons.permissionDenied,
    badgeColor: AppColors.error,
    title: 'Ministry only',
    message: 'You need a Ministry account to see this.',
  ),
  _ => LoadFailedMessage(
    title: "Couldn't load $noun",
    problem: state == MinistryPageState.offline ? ServiceProblem.offline : null,
    onRetry: onRetry,
  ),
};

/// Analytics and Municipalities: the bar, the chips, and every state other
/// than the charts.
class MinistryTabPage extends StatelessWidget {
  const MinistryTabPage({
    super.key,
    required this.tab,
    required this.state,
    required this.noun,
    required this.empty,
    required this.filters,
    required this.children,
    this.onRefresh,
    this.onTabSelected,
    this.onProfileTap,
    this.onNotificationsTap,
  });

  final MinistryTab tab;
  final MinistryPageState state;
  final String noun;

  /// Said when nothing has come in yet; null when something has.
  final String? empty;
  final List<Widget> filters;

  /// Built only once the records are here.
  final List<Widget> Function(BuildContext context, double width) children;
  final Future<void> Function()? onRefresh;
  final ValueChanged<MinistryTab>? onTabSelected;
  final VoidCallback? onProfileTap;
  final VoidCallback? onNotificationsTap;

  static Future<void> _retry(
    BuildContext context,
    Future<void> Function() refresh,
  ) => refreshOrSay(context, refresh, retry: () => _retry(context, refresh));

  @override
  Widget build(BuildContext context) {
    final chrome = MinistryScaffold.contentPadding(context);
    final refresh = onRefresh;
    // From a button: the page or the message bar says how it went.
    final Future<void> Function()? retry = refresh == null
        ? null
        : () => _retry(context, refresh);
    final message = state != MinistryPageState.loaded
        ? ministryStateMessage(state, noun: noun, onRetry: retry)
        : empty != null
        ? AppStateMessage(
            icon: AppIcons.noDataFile,
            badgeColor: AppColors.primary,
            title: 'No reports yet',
            message: empty,
            primaryActionLabel: 'Refresh',
            onPrimaryAction: retry,
          )
        : null;
    return MinistryScaffold(
      selectedTab: tab,
      onNotificationsTap: onNotificationsTap,
      onProfileTap: onProfileTap,
      onTabSelected: onTabSelected ?? (_) {},
      body: state == MinistryPageState.loading
          ? Padding(
              padding: chrome,
              child: GhanaLoadingIndicator(label: 'Loading $noun…'),
            )
          : message != null
          ? ReportListMessage(
              chrome: chrome,
              message: message,
              onRefresh: refresh,
            )
          : _body(context, chrome, refresh),
    );
  }

  Widget _body(
    BuildContext context,
    EdgeInsets chrome,
    Future<void> Function()? refresh,
  ) {
    final list = LayoutBuilder(
      builder: (context, constraints) {
        final cards = children(
          context,
          constraints.maxWidth - AppSpacing.md * 2,
        );
        return ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.xs,
            AppSpacing.md,
            chrome.bottom + AppSpacing.xl,
          ),
          itemCount: cards.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (_, index) => cards[index],
        );
      },
    );
    final page = Padding(
      padding: EdgeInsets.only(top: chrome.top),
      child: CollapsibleListHeader(
        header: Align(
          alignment: AlignmentDirectional.centerStart,
          heightFactor: 1,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              WideContent.topOf(context),
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Row(spacing: AppSpacing.sm, children: filters),
          ),
        ),
        child: list,
      ),
    );
    if (refresh == null) return page;
    // Around the chips as well, so the pull opens right under the bar.
    return GhanaRefreshIndicator(
      onRefresh: refresh,
      topOffset: chrome.top,
      child: page,
    );
  }
}
