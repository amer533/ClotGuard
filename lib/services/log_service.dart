import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/activity.dart';

class LogService {
  static const _prefix = 'daily_';

  static String _keyForDay(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$_prefix$y-$m-$day';
  }

  static Map<String, int> _emptyDay() => {
    for (final l in ActivityLabel.values) l.name: 0,
  };

  Future<void> addMinuteBucket(
    DateTime day,
    Map<ActivityLabel, int> secByLabel,
  ) async {
    final p = await SharedPreferences.getInstance();
    final key = _keyForDay(day);
    final raw = p.getString(key);
    final map = raw == null
        ? _emptyDay()
        : Map<String, dynamic>.from(
            jsonDecode(raw),
          ).map((k, v) => MapEntry(k, (v as num).toInt()));

    secByLabel.forEach((label, secs) {
      final k = label.name;
      map[k] = (map[k] ?? 0) + secs;
    });

    await p.setString(key, jsonEncode(map));
  }

  Future<Map<ActivityLabel, int>> getDayTotals(DateTime day) async {
    final p = await SharedPreferences.getInstance();
    final key = _keyForDay(day);
    final raw = p.getString(key);
    final map = raw == null
        ? _emptyDay()
        : Map<String, dynamic>.from(
            jsonDecode(raw),
          ).map((k, v) => MapEntry(k, (v as num).toInt()));
    return {for (final l in ActivityLabel.values) l: (map[l.name] ?? 0)};
  }

  Future<Map<String, Map<ActivityLabel, int>>> getLastNDays(int n) async {
    final out = <String, Map<ActivityLabel, int>>{};
    for (int i = 0; i < n; i++) {
      final d = DateTime.now().subtract(Duration(days: i));
      out[_keyForDay(d)] = await getDayTotals(d);
    }
    return out;
  }

  Future<void> clearDay(DateTime day) async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_keyForDay(day));
  }

  Future<void> clearAll() async {
    final p = await SharedPreferences.getInstance();
    final keys = p.getKeys();
    for (final k in keys) {
      if (k.startsWith(_prefix)) {
        await p.remove(k);
      }
    }
  }
}
