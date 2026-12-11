// Author: Anshika
//
// Record ids are UUID v4 strings made on the device (shared build rules), so
// a workout saved offline already has the id the cloud will store it under.

import 'dart:math';

final Random _secure = Random.secure();

/// A random version 4 UUID, e.g. `3f2b6c1e-8d4a-4b7f-9a1c-0e5d7b2a6c43`.
String newUuidV4([Random? random]) {
  final source = random ?? _secure;
  final bytes = List<int>.generate(16, (_) => source.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC 4122 variant
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
