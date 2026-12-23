import 'civic_date.dart';

/// Null for a gap. The models write "Location unavailable" and the like for
/// screens that need a word there; a list row leaves the gap out instead.
String? recordedText(String? value) {
  final text = value?.trim() ?? '';
  return text.isEmpty ||
          RegExp(
            r'(not recorded|unavailable)$',
            caseSensitive: false,
          ).hasMatch(text)
      ? null
      : text;
}

/// A day inside a phrase: "today", "yesterday" or "11 Dec".
String civicDayWord(DateTime at, {DateTime? now}) {
  final day = formatCivicDay(at, now: now);
  return day == 'Today' || day == 'Yesterday' ? day.toLowerCase() : day;
}

/// "Fixed 16 Dec" from "fixed 16 Dec", for a phrase that opens a line.
String sentenceStart(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
