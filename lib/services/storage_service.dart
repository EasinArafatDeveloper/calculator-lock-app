import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const String _passcodeKey = 'vault_passcode';
  static const String _isPasscodeSetKey = 'is_passcode_set';

  // Check if passcode is set
  static Future<bool> isPasscodeSet() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_isPasscodeSetKey) ?? false;
  }

  // Get saved passcode
  static Future<String?> getPasscode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_passcodeKey);
  }

  // Set new passcode
  static Future<void> setPasscode(String passcode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_passcodeKey, passcode);
    await prefs.setBool(_isPasscodeSetKey, true);
  }
}
