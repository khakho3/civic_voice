import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/core/widgets/ghana_refresh_indicator.dart';
import 'package:civic_voice/features/admin/screens/admin_system_activity_screen.dart';
import 'package:civic_voice/features/admin/services/admin_activity_repository.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/widgets/search_filter_list.dart';
import 'admin_activity_contract_test.dart' show auditPageFixture;

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'activity search and rows stay mounted through repeated refresh and error dark=$dark',
      (tester) async {
        var fail = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.dark : AppTheme.light,
            home: AdminSystemActivityScreen(
              repository: AdminActivityRepository(
                owner: () => 'admin',
                credential: () async => 'fixture',
                list: (_, _) async => fail
                    ? throw const ApiException(statusCode: 503, message: 'x')
                    : auditPageFixture(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final rail = tester.element(find.byType(SearchFilterList));
        final refresh = tester
            .widget<GhanaRefreshIndicator>(find.byType(GhanaRefreshIndicator))
            .onRefresh;
        for (var i = 0; i < 3; i++) {
          fail = i == 1;
          await refresh();
          await tester.pumpAndSettle();
          expect(tester.element(find.byType(SearchFilterList)), same(rail));
          expect(find.text('Account access updated'), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
        AdminActivityRepository.invalidateSession();
        await tester.pump();
        expect(find.byType(SearchFilterList), findsNothing);
      },
    );
  }
}
