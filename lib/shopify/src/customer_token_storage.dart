import 'dart:developer';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the customer access token in Keychain / Keystore, one entry per store.
/// Falls back to SharedPreferences when secure storage is unavailable.
class CustomerTokenStorage {
  CustomerTokenStorage._();

  // this_device: the token must not reach other devices through backups or iCloud.
  static const _secure = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  static final Map<String, Future<bool>> _ready = {};

  static String _secureKey(String storeUrl) =>
      'shopify_flutter_customer_token_$storeUrl';

  static String _migratedKey(String storeUrl) =>
      'shopify_flutter_customer_token_secured_$storeUrl';

  static Future<bool> _isReady(String storeUrl) =>
      _ready[storeUrl] ??= _migrate(storeUrl);

  /// Moves the token saved by older versions out of SharedPreferences.
  static Future<bool> _migrate(String storeUrl) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_migratedKey(storeUrl)) ?? false) return true;
    try {
      // The iOS Keychain survives an uninstall: drop the previous install's token.
      await _secure.delete(key: _secureKey(storeUrl));
      final legacy = prefs.getString(storeUrl);
      if (legacy != null) {
        await _secure.write(key: _secureKey(storeUrl), value: legacy);
      }
      await prefs.setBool(_migratedKey(storeUrl), true);
      await prefs.remove(storeUrl);
      return true;
    } catch (e) {
      log('Secure storage unavailable, token stays in prefs: $e');
      return false;
    }
  }

  /// Returns the saved token JSON, or null when signed out.
  static Future<String?> read(String storeUrl) async {
    if (await _isReady(storeUrl)) {
      try {
        final value = await _secure.read(key: _secureKey(storeUrl));
        if (value != null) return value;
      } catch (e) {
        log('Secure read failed, using prefs: $e');
      }
    }
    return (await SharedPreferences.getInstance()).getString(storeUrl);
  }

  /// Saves the token JSON.
  static Future<void> write(String storeUrl, String value) async {
    final prefs = await SharedPreferences.getInstance();
    if (await _isReady(storeUrl)) {
      try {
        await _secure.write(key: _secureKey(storeUrl), value: value);
        await prefs.remove(storeUrl);
        return;
      } catch (e) {
        log('Secure write failed, using prefs: $e');
        // read() prefers secure storage: a stale value there would win.
        await _deleteSecure(storeUrl);
      }
    }
    await prefs.setString(storeUrl, value);
  }

  /// Deletes the token from both storages.
  static Future<void> remove(String storeUrl) async {
    if (await _isReady(storeUrl)) await _deleteSecure(storeUrl);
    await (await SharedPreferences.getInstance()).remove(storeUrl);
  }

  static Future<void> _deleteSecure(String storeUrl) async {
    try {
      await _secure.delete(key: _secureKey(storeUrl));
    } catch (e) {
      log('Secure delete failed: $e');
    }
  }

  /// Simulates an app restart.
  @visibleForTesting
  static void resetForTest() => _ready.clear();
}
