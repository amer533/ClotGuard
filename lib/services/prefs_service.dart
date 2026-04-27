import 'package:shared_preferences/shared_preferences.dart';
import '../domain/user_prefs.dart';

class PrefsService {
  static const _kPrefsKey = 'user_prefs';

  Future<UserPrefs> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_kPrefsKey);
    if (raw == null) return UserPrefs.defaults();
    try {
      return UserPrefs.fromJson(raw);
    } catch (_) {
      return UserPrefs.defaults();
    }
  }

  Future<void> save(UserPrefs prefs) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kPrefsKey, prefs.toJson());
  }
}
