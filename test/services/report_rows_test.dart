import 'package:civic_voice/services/report_rows.dart';
import 'package:flutter_test/flutter_test.dart';

String _parse(Map<String, dynamic> row) {
  final id = row['id'];
  if (id is! String) throw const FormatException('bad row');
  return id;
}

void main() {
  test('one malformed report is left out and the rest still load', () {
    final rows = [
      {'id': 'a'},
      {'id': 7},
      {'id': 'b'},
    ];
    expect(parseReportRows(rows, _parse), ['a', 'b']);
  });

  test('an empty list stays empty', () {
    expect(parseReportRows(const <Map<String, dynamic>>[], _parse), isEmpty);
  });

  test('a list where every report is malformed still fails', () {
    expect(
      () => parseReportRows([
        {'id': 1},
        {'id': null},
      ], _parse),
      throwsFormatException,
    );
  });

  test('the response must hold a reports array of records', () {
    expect(() => reportRowsFrom(null), throwsFormatException);
    expect(() => reportRowsFrom(['x', 3]), throwsFormatException);
    expect(
      reportRowsFrom([
        {'id': 'a'},
        'x',
      ]),
      [
        {'id': 'a'},
      ],
    );
    expect(reportRowsFrom(const []), isEmpty);
  });
}
