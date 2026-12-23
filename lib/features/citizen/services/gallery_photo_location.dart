import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lets Android hand over the place saved in a gallery photo, so a report can
/// show that the photo was taken at the pin even when it is sent later.
///
/// - Android 13 and newer: the system photo picker, which asks the person
///   itself (see `MainActivity.startActivityForResult`).
/// - Android 10 to 12: a permission, asked once. Refusing it changes nothing
///   else: photos can still be picked and the missing place costs no points.
/// - iPhone: the system picker shares it unless the person turns it off.
class GalleryPhotoLocation {
  const GalleryPhotoLocation._();

  static const _channel = MethodChannel('civic_voice/config');
  static const _askedKey = 'photo_location_permission_asked';

  /// Call before opening the gallery. Never throws.
  static Future<void> prepare() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final opensPicker =
          await _channel.invokeMethod<bool>('opensPhotoPicker') ?? false;
      final picker = ImagePickerPlatform.instance;
      if (picker is ImagePickerAndroid) {
        picker.useAndroidPhotoPicker = opensPicker;
      }
      if (opensPicker) return;

      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_askedKey) ?? false) return;
      await prefs.setBool(_askedKey, true);
      await Permission.accessMediaLocation.request();
    } catch (_) {
      // Picking a photo must not depend on this.
    }
  }
}
