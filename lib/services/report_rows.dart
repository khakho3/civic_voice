/// Parses a list of report records so one malformed record is left out
/// instead of hiding the whole list.
///
/// A list where every record fails still throws, so a broken response never
/// reads as "no reports".
List<T> parseReportRows<T>(
  List<Map<String, dynamic>> rows,
  T Function(Map<String, dynamic> row) parse,
) {
  final parsed = <T>[];
  Object? firstError;
  StackTrace? firstStack;
  for (final row in rows) {
    try {
      parsed.add(parse(row));
    } catch (error, stack) {
      firstError ??= error;
      firstStack ??= stack;
    }
  }
  if (rows.isNotEmpty && parsed.isEmpty && firstError != null) {
    Error.throwWithStackTrace(firstError, firstStack!);
  }
  return parsed;
}

/// Reads the `reports` array of a list response, keeping only map records.
List<Map<String, dynamic>> reportRowsFrom(Object? rows) {
  if (rows is! List) {
    throw const FormatException('The report list could not be read.');
  }
  final maps = rows.whereType<Map<String, dynamic>>().toList();
  if (rows.isNotEmpty && maps.isEmpty) {
    throw const FormatException('The report list could not be read.');
  }
  return maps;
}
