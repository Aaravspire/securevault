import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const String keyUsername = 'vault_username';
  static const String keyTrustedWifi = 'trusted_wifi_ssid';
  static const String keyGeneratorEnabled = 'password_generator_enabled';
  static const String keyClipboardClear = 'clipboard_clear';
  static const String keyClearDelay = 'clear_delay';

  static Future<bool> getBool(String key, {bool def = true}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(key) ?? def;
  }

  static Future<void> setBool(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  static Future<String> getString(String key, {String def = ''}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(key) ?? def;
  }

  static Future<void> setString(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
  }

  static Future<int> getInt(String key, {int def = 10}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(key) ?? def;
  }

  static Future<void> setInt(String key, int value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(key, value);
  }

  static Future<void> remove(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key);
  }
}