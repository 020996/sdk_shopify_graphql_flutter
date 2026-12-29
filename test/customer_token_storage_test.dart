import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shopify_flutter/shopify/src/customer_token_storage.dart';

const store = 'https://demo.myshopify.com';
const secureKey = 'shopify_flutter_customer_token_$store';
const secure = FlutterSecureStorage();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    CustomerTokenStorage.resetForTest();
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('moves the token of an older version out of prefs', () async {
    SharedPreferences.setMockInitialValues({store: 'old'});
    expect(await CustomerTokenStorage.read(store), 'old');
    expect(await secure.read(key: secureKey), 'old');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(store), isFalse);

    CustomerTokenStorage.resetForTest();
    expect(await CustomerTokenStorage.read(store), 'old');
  });

  test('drops a Keychain token left by a previous install', () async {
    FlutterSecureStorage.setMockInitialValues({secureKey: 'stale'});
    expect(await CustomerTokenStorage.read(store), isNull);
  });

  test('write and remove never leave the token in prefs', () async {
    await CustomerTokenStorage.write(store, 'new');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(store), isFalse);
    expect(await CustomerTokenStorage.read(store), 'new');

    await CustomerTokenStorage.remove(store);
    CustomerTokenStorage.resetForTest();
    expect(await CustomerTokenStorage.read(store), isNull);
  });

  test('falls back to prefs when secure storage is broken', () async {
    SharedPreferences.setMockInitialValues({store: 'old'});
    FlutterSecureStoragePlatform.instance = _BrokenStorage();
    expect(await CustomerTokenStorage.read(store), 'old');
    await CustomerTokenStorage.write(store, 'new');
    expect(await CustomerTokenStorage.read(store), 'new');
    await CustomerTokenStorage.remove(store);
    expect(await CustomerTokenStorage.read(store), isNull);
  });
}

class _BrokenStorage extends FlutterSecureStoragePlatform {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw PlatformException(code: 'broken');
}
