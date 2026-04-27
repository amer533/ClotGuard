import 'dart:convert';
import 'package:flutter/material.dart';

class UserPrefs {
  final bool notificationsEnabled;
  final int sedentaryThresholdMin; // دقائق الجلوس قبل التنبيه
  final int microbreakEveryMin; // كل كم دقيقة نذكّره يقوم
  final int microbreakMin; // طول الاستراحة بالدقائق
  final TimeOfDay monitoringStart; // ساعة بدء المراقبة
  final TimeOfDay monitoringEnd; // ساعة نهاية المراقبة
  /// 1=Mon .. 7=Sun
  final Set<int> daysOfWeek;

  /// جديد: هدف نشاط يومي (دقائق نشاط/مشي...)
  final int dailyActiveGoalMin;

  const UserPrefs({
    required this.notificationsEnabled,
    required this.sedentaryThresholdMin,
    required this.microbreakEveryMin,
    required this.microbreakMin,
    required this.monitoringStart,
    required this.monitoringEnd,
    required this.daysOfWeek,
    required this.dailyActiveGoalMin,
  });

  factory UserPrefs.defaults() => const UserPrefs(
    notificationsEnabled: true,
    sedentaryThresholdMin: 30,
    microbreakEveryMin: 30,
    microbreakMin: 2,
    monitoringStart: TimeOfDay(hour: 8, minute: 0),
    monitoringEnd: TimeOfDay(hour: 22, minute: 0),
    daysOfWeek: {1, 2, 3, 4, 5, 6, 7},
    dailyActiveGoalMin: 45,
  );

  Map<String, dynamic> toMap() => {
    'notificationsEnabled': notificationsEnabled,
    'sedentaryThresholdMin': sedentaryThresholdMin,
    'microbreakEveryMin': microbreakEveryMin,
    'microbreakMin': microbreakMin,
    'startMin': monitoringStart.hour * 60 + monitoringStart.minute,
    'endMin': monitoringEnd.hour * 60 + monitoringEnd.minute,
    'days': daysOfWeek.toList(),
    'dailyActiveGoalMin': dailyActiveGoalMin,
  };

  factory UserPrefs.fromMap(Map<String, dynamic> m) {
    int toHour(int mins) => (mins ~/ 60);
    int toMin(int mins) => (mins % 60);
    final startM = (m['startMin'] as num).toInt();
    final endM = (m['endMin'] as num).toInt();
    final days = List.from(m['days']).map((e) => (e as num).toInt()).toSet();

    return UserPrefs(
      notificationsEnabled: m['notificationsEnabled'] as bool,
      sedentaryThresholdMin: (m['sedentaryThresholdMin'] as num).toInt(),
      microbreakEveryMin: (m['microbreakEveryMin'] as num).toInt(),
      microbreakMin: (m['microbreakMin'] as num).toInt(),
      monitoringStart: TimeOfDay(hour: toHour(startM), minute: toMin(startM)),
      monitoringEnd: TimeOfDay(hour: toHour(endM), minute: toMin(endM)),
      daysOfWeek: days,
      dailyActiveGoalMin:
          (m['dailyActiveGoalMin'] as num?)?.toInt() ?? 45, // توافق خلفي
    );
  }

  String toJson() => jsonEncode(toMap());
  factory UserPrefs.fromJson(String s) => UserPrefs.fromMap(jsonDecode(s));
}
