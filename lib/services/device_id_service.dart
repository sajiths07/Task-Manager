import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

/// Resolves a stable-enough device id for guest task restore after reinstall.
///
/// On Android this uses [AndroidDeviceInfo.id] (Settings.Secure.ANDROID_ID),
/// which typically survives app uninstall on the same device (not factory reset).
class DeviceIdService {
  DeviceIdService._();

  static final DeviceIdService instance = DeviceIdService._();

  final DeviceInfoPlugin _plugin = DeviceInfoPlugin();
  String? _cached;

  Future<String> getId() async {
    if (_cached != null) return _cached!;

    try {
      if (!kIsWeb && Platform.isAndroid) {
        final info = await _plugin.androidInfo;
        final id = info.id.trim();
        if (id.isNotEmpty && id != 'unknown') {
          _cached = id;
          return _cached!;
        }
      }

      if (!kIsWeb && Platform.isIOS) {
        final info = await _plugin.iosInfo;
        final id = info.identifierForVendor?.trim();
        if (id != null && id.isNotEmpty) {
          _cached = id;
          return _cached!;
        }
      }

      if (!kIsWeb && Platform.isWindows) {
        final info = await _plugin.windowsInfo;
        final id = info.deviceId.trim();
        if (id.isNotEmpty) {
          _cached = id;
          return _cached!;
        }
      }
    } catch (e) {
      debugPrint('DeviceIdService: failed to read device id: $e');
    }

    // Last resort — does not survive reinstall; still allows same-session sync.
    _cached = const Uuid().v4();
    return _cached!;
  }

  /// Firestore / local owner key for guest sessions.
  Future<String> getGuestOwnerId() async {
    final id = await getId();
    return 'guest_$id';
  }
}
