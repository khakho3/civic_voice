import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/collapsible_list_header.dart';
import '../../../widgets/report_rows.dart';
import '../../../widgets/role_sidebar.dart';
import 'ministry_scaffold.dart';

/// What the national records are doing.
enum MinistryPageState { loading, loaded, offline, error, unauthorized }

/// The message for every state but loading and loaded. [noun] is what could
/// not be loaded, such as "analytics".
AppStateMessage ministryStateMessage(
  MinistryPageState state, {
  required String noun,
  VoidCallback? onRetry,
}) => switch (state) {
  MinistryPageState.unauthorized => const AppStateMessage(
    icon: AppIcons.permissionDenied,
    badgeColor: AppColors.error,
    title: 'Ministry only',
    message: 'You need a Ministry account to see this.',
  ),
  _ => AppStateMessage(
    icon: state == MinistryPageState.offline
        ? AppIcons.offline
        : AppIcons.warning,
    badgeColor: AppColors.error,
    title: state == MinistryPageState.offline
        ? "You're offline"
        : "Couldn't load $noun",
    message: 'Check your connection and try again.',
    primaryActionLabel: 'Try again',
    onPrimaryAction: onRetry,
    primaryActionColor: AppColors.error,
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

  /// The records' own state says how a refresh went.
  Future<void> _refresh() async {
    try {
      await onRefresh?.call();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final chrome = MinistryScaffold.contentPadding(context);
    final retry = onRefresh == null ? null : _refresh;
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
              onRefresh: retry,
            )
          : _body(context, chrome, retry),
    );
  }

  Widget _body(
    BuildContext context,
    EdgeInsets chrome,
    Future<void> Function()? refresh,
  ) {
    Widget list = LayoutBuilder(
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
    if (refresh != null) {
      list = GhanaRefreshIndicator(onRefresh: refresh, child: list);
    }
    return Padding(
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
  }
}
