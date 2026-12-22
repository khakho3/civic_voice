import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  // The web's "Continue in app" button opens civicvoice://open. Without this
  // filter Android can't match it and the button always goes to the Play Store.
  test('the main activity opens civicvoice://open from a browser', () {
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();
    final filters = RegExp(
      r'<intent-filter>[\s\S]*?</intent-filter>',
    ).allMatches(manifest).map((match) => match.group(0)!);
    final link = filters.singleWhere(
      (filter) => filter.contains('android:scheme="civicvoice"'),
    );
    expect(link, contains('android:host="open"'));
    expect(link, contains('android.intent.action.VIEW'));
    expect(link, contains('android.intent.category.DEFAULT'));
    expect(link, contains('android.intent.category.BROWSABLE'));
    expect(
      RegExp(
        r'flutter_deeplinking_enabled"\s+android:value="false"',
      ).hasMatch(manifest),
      isTrue,
    );
  });
}
