import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../services/api_client.dart';

/// The assembly a pin belongs to, by the rule the server routes reports with.
/// '' when no assembly covers it. Null when the server can't say, so the
/// screen shows nothing rather than a guess.
Future<String?> findAssembly(LatLng pin) async {
  try {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) return null;
    final result = await ApiClient.instance.assemblyFor(
      idToken: token,
      latitude: pin.latitude,
      longitude: pin.longitude,
    );
    if (!result.containsKey('assembly')) return null;
    return (result['assembly'] as String?)?.trim() ?? '';
  } catch (_) {
    return null;
  }
}
