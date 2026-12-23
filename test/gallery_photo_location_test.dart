import 'package:civic_voice/features/citizen/services/gallery_photo_location.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const config = MethodChannel('civic_voice/config');
  const permissions = MethodChannel('flutter.baseflow.com/permissions/methods');
  late ImagePickerAndroid picker;
  late int asked;

  void phone({required bool opensPicker, int answer = 1}) {
    messenger.setMockMethodCallHandler(config, (_) async => opensPicker);
    messenger.setMockMethodCallHandler(permissions, (call) async {
      asked++;
      return {(call.arguments as List).single as int: answer};
    });
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    asked = 0;
    picker = ImagePickerAndroid();
    ImagePickerPlatform.instance = picker;
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(config, null);
    messenger.setMockMethodCallHandler(permissions, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test(
    'Android 13 and newer use the photo picker, with no permission',
    () async {
      phone(opensPicker: true);
      await GalleryPhotoLocation.prepare();
      expect(picker.useAndroidPhotoPicker, isTrue);
      expect(asked, 0);
    },
  );

  test('older Android asks once, even after a no', () async {
    phone(opensPicker: false, answer: 0);
    await GalleryPhotoLocation.prepare();
    await GalleryPhotoLocation.prepare();
    expect(picker.useAndroidPhotoPicker, isFalse);
    expect(asked, 1);
  });

  test('a failure never stops the picker from opening', () async {
    messenger.setMockMethodCallHandler(
      config,
      (_) async => throw PlatformException(code: 'broken'),
    );
    await GalleryPhotoLocation.prepare();
    expect(asked, 0);
  });

  test('iPhone is left alone', () async {
    phone(opensPicker: true);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await GalleryPhotoLocation.prepare();
    expect(picker.useAndroidPhotoPicker, isFalse);
    expect(asked, 0);
  });
}
