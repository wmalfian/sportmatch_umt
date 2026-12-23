import 'package:shared_preferences/shared_preferences.dart';

/// Persists local user preferences cleanly using SharedPreferences.
class AppPreferences {
  static const String _keyRadiusKm = 'defaultRadiusKm';
  static const String _keyEligibleOnly = 'defaultEligibleOnly';
  static const String _keyMatchSort = 'defaultMatchSort';
  static const String _keyRemindersEnabled = 'remindersEnabled';
  static const String _keyReminderLeadMinutes = 'reminderLeadMinutes';
  static const String _keyPushEnabled = 'pushEnabled';

  static Future<double?> getDefaultRadiusKm() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getDouble(_keyRadiusKm);
    } catch (_) {
      return null;
    }
  }

  static Future<void> setDefaultRadiusKm(double? radiusKm) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (radiusKm == null) {
        await prefs.remove(_keyRadiusKm);
      } else {
        await prefs.setDouble(_keyRadiusKm, radiusKm);
      }
    } catch (_) {}
  }

  static Future<bool> getDefaultEligibleOnly() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyEligibleOnly) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setDefaultEligibleOnly(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyEligibleOnly, value);
    } catch (_) {}
  }

  static Future<String> getDefaultMatchSort() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyMatchSort) ?? 'newest';
    } catch (_) {
      return 'newest';
    }
  }

  static Future<void> setDefaultMatchSort(String sortName) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyMatchSort, sortName);
    } catch (_) {}
  }

  static Future<bool> getRemindersEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyRemindersEnabled) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setRemindersEnabled(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyRemindersEnabled, value);
    } catch (_) {}
  }

  static Future<int> getReminderLeadMinutes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt(_keyReminderLeadMinutes) ?? 60;
    } catch (_) {
      return 60;
    }
  }

  static Future<void> setReminderLeadMinutes(int minutes) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keyReminderLeadMinutes, minutes);
    } catch (_) {}
  }

  static Future<bool> getPushEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyPushEnabled) ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> setPushEnabled(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyPushEnabled, value);
    } catch (_) {}
  }
}
