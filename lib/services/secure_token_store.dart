import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Encrypted token storage backed by Android Keystore / iOS Keychain
/// (`flutter_secure_storage`), with automatic one-time migration from legacy
/// `SharedPreferences` keys and a clean fallback for unit/widget tests where
/// the native secure-storage channel is unavailable.
class SecureTokenStore {
  SecureTokenStore._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static String _deletedKey(String key) => 'ems.secureDeleted.$key';
  @visibleForTesting
  static bool debugForceNativeStorage = false;

  static bool get _bypassNativeStorage {
    if (debugForceNativeStorage) return false;
    try {
      return WidgetsBinding.instance.runtimeType.toString().contains('Test');
    } catch (_) {
      return false;
    }
  }

  /// Returns the key used to store a switched account's instant-switch token.
  static String recentAccountTokenKey(String username) =>
      'ems.recentToken.${username.trim().toLowerCase()}';

  /// Reads a token from secure storage, migrating any legacy plaintext value
  /// from [SharedPreferences] on first access.
  static Future<String?> readToken(String key) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_deletedKey(key)) == true) return null;
    if (_bypassNativeStorage) {
      return prefs.getString(key);
    }
    try {
      final secure = await _storage.read(key: key);
      if (secure != null && secure.isNotEmpty) {
        return secure;
      }
      final legacy = prefs.getString(key);
      if (legacy != null && legacy.isNotEmpty) {
        await _storage.write(key: key, value: legacy);
        await prefs.remove(key);
        return legacy;
      }
      return null;
    } catch (_) {
      await prefs.remove(key);
      return null;
    }
  }

  /// Writes [value] into secure storage and removes any legacy plaintext entry
  /// in [SharedPreferences]. Returns `true` when stored in secure storage, or
  /// `false` if it fell back to [SharedPreferences] (e.g. in unit/widget tests).
  static Future<bool> writeToken(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    if (_bypassNativeStorage) {
      await prefs.setString(key, value);
      await prefs.remove(_deletedKey(key));
      return false;
    }
    try {
      await _storage.write(key: key, value: value);
      await prefs.remove(key);
      await prefs.remove(_deletedKey(key));
      return true;
    } catch (_) {
      await prefs.remove(key);
      throw Exception('Secure storage is unavailable. Please try again.');
    }
  }

  /// Deletes [key] from both secure storage and [SharedPreferences].
  static Future<void> deleteToken(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_deletedKey(key), true);
    if (!_bypassNativeStorage) {
      try {
        await _storage.delete(key: key);
      } catch (_) {}
    }
    await prefs.remove(key);
  }
}
