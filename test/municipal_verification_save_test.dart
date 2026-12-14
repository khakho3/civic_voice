import 'dart:convert';

import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const checklist = {
    'issueConfirmed': true,
    'photosReviewed': true,
    'locationValidated': true,
    'notDuplicate': true,
    'citizenContacted': false,
  };

  test('checklist save is a JSON PUT with the expected revision', () async {
    final saved = await http.runWithClient(
      () => ApiClient.instance.saveReportVerification(
        'fixture-record',
        idToken: 'fixture-token',
        expectedRevision: 2,
        checklist: checklist,
      ),
      () => MockClient((request) async {
        expect(request.method, 'PUT');
        expect(request.url.path, '/api/reports/fixture-record/verification');
        expect(request.headers['content-type'], startsWith('application/json'));
        expect(jsonDecode(request.body), {
          'expectedRevision': 2,
          'checklist': checklist,
        });
        return http.Response(
          jsonEncode({
            'reportId': 'fixture-record',
            'verification': {
              'revision': 3,
              'checklist': checklist,
              'savedAt': '2026-12-13T10:00:00.000Z',
              'savedBy': 'fixture-officer',
              'verifiedAt': '2026-12-13T10:00:00.000Z',
            },
          }),
          200,
        );
      }),
    );
    expect(saved['revision'], 3);
    expect(saved['verifiedAt'], isNotNull);
  });

  test('a stale revision surfaces as a 409 for the screen to reload', () {
    expect(
      http.runWithClient(
        () => ApiClient.instance.saveReportVerification(
          'fixture-record',
          idToken: 'fixture-token',
          expectedRevision: 0,
          checklist: checklist,
        ),
        () => MockClient(
          (_) async => http.Response(
            jsonEncode({'error': 'Checklist changed. Reload the report.'}),
            409,
          ),
        ),
      ),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 409)),
    );
  });

  test('a mismatched confirmation is not trusted', () {
    expect(
      http.runWithClient(
        () => ApiClient.instance.saveReportVerification(
          'fixture-record',
          idToken: 'fixture-token',
          expectedRevision: 0,
          checklist: checklist,
        ),
        () => MockClient(
          (_) async => http.Response(
            jsonEncode({'reportId': 'another-record', 'verification': {}}),
            200,
          ),
        ),
      ),
      throwsA(isA<ApiException>()),
    );
  });

  test('report reads carry the saved checklist and revision', () {
    final report = IncomingReportItem.fromApi({
      'id': 'fixture-record',
      'publicReference': 'CV-2026-FIXTURE01',
      'status': 'UNDER_REVIEW',
      'verificationRevision': 3,
      'verificationChecklist': checklist,
      'verifiedAt': '2026-12-13T10:00:00.000Z',
    });
    expect(report.verificationRevision, 3);
    expect(report.verificationChecklist, checklist);
    expect(report.verifiedAt, isNotNull);
    final unsaved = IncomingReportItem.fromApi({
      'id': 'fixture-record',
      'status': 'SUBMITTED',
    });
    expect(unsaved.verificationRevision, 0);
    expect(unsaved.verificationChecklist, isNull);
  });
}
