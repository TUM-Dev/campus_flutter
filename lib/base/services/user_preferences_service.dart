import 'package:campus_flutter/base/enums/user_preference.dart';
import 'package:campus_flutter/base/networking/apis/tumOnlineApi/tum_online_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserPreferencesService {
  final SharedPreferences sharedPreferences;

  UserPreferencesService(this.sharedPreferences);

  String _key(UserPreference preference) =>
      TumOnlineConfig.isQuality && preference == UserPreference.calendarSync
      ? 'calendarSync_quality'
      : preference.name;

  Object? load<T>(UserPreference userPreference) {
    final key = _key(userPreference);
    try {
      if (userPreference.type == String) {
        return sharedPreferences.getString(key);
      } else if (userPreference.type == int) {
        return sharedPreferences.getInt(key);
      } else if (userPreference.type == bool) {
        return sharedPreferences.getBool(key);
      } else if (userPreference.type == List<String>) {
        return sharedPreferences.getStringList(key);
      } else {
        return sharedPreferences.get(key);
      }
    } catch (_) {
      return null;
    }
  }

  void save(UserPreference userPreference, Object? value) {
    final key = _key(userPreference);
    try {
      if (userPreference.type == String && value is String) {
        sharedPreferences.setString(key, value);
      } else if (userPreference.type == int && value is int) {
        sharedPreferences.setInt(key, value);
      } else if (userPreference.type == bool && value is bool) {
        sharedPreferences.setBool(key, value);
      } else if ((userPreference.type == List<String>) &&
          value is List<String>) {
        sharedPreferences.setStringList(key, value);
      } else if (value == null) {
        sharedPreferences.remove(key);
      }
    } catch (_) {}
  }

  void reset(UserPreference userPreference) {
    sharedPreferences.remove(_key(userPreference));
  }

  void resetAll() {
    for (var element in UserPreference.values) {
      reset(element);
    }
  }
}
