import 'package:shared_preferences/shared_preferences.dart';

class SettingsService {
  static const String _keyboardTypeKey = 'keyboard_type';
  
  static const String keyboardTypeSystem = 'system';
  static const String keyboardTypeCustom = 'custom';
  
  static SettingsService? _instance;
  SharedPreferences? _prefs;
  
  SettingsService._();
  
  static Future<SettingsService> getInstance() async {
    _instance ??= SettingsService._();
    _instance!._prefs ??= await SharedPreferences.getInstance();
    return _instance!;
  }
  
  Future<bool> getUseSystemKeyboard() async {
    final keyboardType = _prefs?.getString(_keyboardTypeKey) ?? keyboardTypeCustom;
    return keyboardType == keyboardTypeSystem;
  }
  
  Future<void> setUseSystemKeyboard(bool useSystem) async {
    final keyboardType = useSystem ? keyboardTypeSystem : keyboardTypeCustom;
    await _prefs?.setString(_keyboardTypeKey, keyboardType);
  }
  
  Future<String> getKeyboardType() async {
    return _prefs?.getString(_keyboardTypeKey) ?? keyboardTypeCustom;
  }
}