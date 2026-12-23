// lib/core/utils/device_integrity.dart
//
// Whether this device is one the app is willing to run on.
//
// A rooted or jailbroken device can read another app's memory, strip
// FLAG_SECURE with a Magisk module, and hook the video player directly — so
// every other protection in the app rests on this one being true. Blocking
// here is not about the device owner; it is about the lessons.
//
// Emulators and simulators are allowed. Google Play's pre-launch report, Play
// review and Apple review all run the release build on them, and an app that
// refuses to start there is rejected.
//
// **This is a client-side check, and a determined attacker on a rooted device
// can patch it out.** It stops the casual case, which is most of it. Making
// it un-patchable means server-side attestation.
import 'package:flutter/foundation.dart';
import 'package:safe_device/safe_device.dart';
import 'package:safe_device/safe_device_config.dart';

enum IntegrityVerdict {
  ok,

  /// Rooted (Android) or jailbroken (iOS) physical device.
  compromised,
}

class DeviceIntegrity {
  const DeviceIntegrity._();

  /// Runs the checks. Never throws: a plugin that fails to answer must not
  /// lock every student out of the app.
  static Future<IntegrityVerdict> check() async {
    // Debug and profile builds run on emulators all day, and an attacker
    // cannot ship a debug build to the store anyway.
    if (kDebugMode || kProfileMode) return IntegrityVerdict.ok;

    try {
      // Turn the mock-location check off before the first call. Left on (the
      // package default), the first SafeDevice call starts location updates,
      // and the app neither uses location nor declares the permission.
      SafeDevice.init(const SafeDeviceConfig(mockLocationCheckEnabled: false));
    } catch (_) {
      // Ignore: the checks below fail open on their own.
    }

    return decide(
      isRealDevice: () => SafeDevice.isRealDevice,
      isJailBroken: () => SafeDevice.isJailBroken,
    );
  }

  /// The decision, with the native calls passed in so tests can drive it.
  ///
  /// Only `isJailBroken` and `isRealDevice` are used. Developer options, USB
  /// debugging and mock location are never consulted, so turning those on
  /// does not block anyone.
  @visibleForTesting
  static Future<IntegrityVerdict> decide({
    required Future<bool> Function() isRealDevice,
    required Future<bool> Function() isJailBroken,
  }) async {
    try {
      // An emulator is allowed, and its root check is skipped: Android's
      // check flags emulator images that ship an `su` binary (the stock
      // Google APIs images do), which would block store review by another
      // route.
      if (!await isRealDevice()) return IntegrityVerdict.ok;

      if (await isJailBroken()) return IntegrityVerdict.compromised;

      return IntegrityVerdict.ok;
    } catch (_) {
      // Fail open, deliberately. A student whose device the plugin cannot
      // read is far more likely to be on an unusual-but-honest phone than to
      // be an attacker — and an attacker would simply patch this out anyway.
      return IntegrityVerdict.ok;
    }
  }
}
