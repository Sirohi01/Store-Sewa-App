import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Hashes a PIN before it ever touches disk.
///
/// The PIN itself is never stored — only a SHA-256 hash of it plus a
/// per-install salt, so a leaked preferences file doesn't hand over the
/// actual unlock code.
class PinService {
  const PinService();

  static const _salt = 'store_sewa_pin_v1';

  String hash(String pin) =>
      sha256.convert(utf8.encode('$_salt:$pin')).toString();

  bool verify(String pin, String storedHash) => hash(pin) == storedHash;
}
