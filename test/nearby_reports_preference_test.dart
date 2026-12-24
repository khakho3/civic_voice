import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/nearby_reports_preference.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final cache = AppCacheService.instance;
  bool? saved;
  var online = true;
  late NearbyReportsPreference preference;

  Future<void> open({Map<String, Object> phone = const {}}) async {
    SharedPreferences.setMockInitialValues(phone);
    await cache.initialize(accountId: 'one');
  }

  setUp(() {
    saved = null;
    online = true;
    preference = NearbyReportsPreference.withDependencies(
      credential: () async => 'token',
      read: (_) async => online ? saved : throw StateError('offline'),
      save: (_, value) async =>
          online ? saved = value : throw StateError('offline'),
    );
  });

  test('is on until chosen, and saves nothing for the person', () async {
    await open();
    await preference.sync();
    expect(cache.nearbySecondingEnabled, isTrue);
    expect(saved, isNull);
  });

  test('saves on the account and follows a change made on the web', () async {
    await open();
    await preference.setEnabled(false);
    expect(saved, isFalse);
    saved = true;
    await preference.sync();
    expect(cache.nearbySecondingEnabled, isTrue);
    expect(cache.nearbyReportsEnabled.value, isTrue);
  });

  test('keeps an older off from this phone when the account says on', () async {
    await open(phone: {'nearby_seconding_enabled_v1': false});
    saved = true;
    expect(cache.nearbySecondingEnabled, isFalse);
    await preference.sync();
    expect(saved, isFalse);
    // Once moved over, a later on from the web is followed.
    saved = true;
    await preference.sync();
    expect(cache.nearbySecondingEnabled, isTrue);
  });

  test('lets the account overrule an older on from this phone', () async {
    await open(phone: {'nearby_seconding_enabled_v1': true});
    saved = false;
    await preference.sync();
    expect(cache.nearbySecondingEnabled, isFalse);
  });

  test('works offline and saves at the next sync', () async {
    await open();
    online = false;
    await preference.setEnabled(false);
    await cache.initialize(accountId: 'one');
    expect(cache.nearbySecondingEnabled, isFalse);
    expect(saved, isNull);
    online = true;
    await preference.sync();
    expect(saved, isFalse);
  });

  test("never mixes two accounts' choices on one phone", () async {
    await open();
    await preference.setEnabled(false);
    await cache.activateAccount('two');
    expect(cache.nearbySecondingEnabled, isTrue);
    await cache.activateAccount('one');
    expect(cache.nearbySecondingEnabled, isFalse);
  });
}
