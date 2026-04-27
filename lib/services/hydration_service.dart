import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';

/// الحالة الحالية لشرب الماء.
class HydrationState {
  final int targetMl; // الهدف اليومي (مل)
  final int todayMl; // كم شرب اليوم (مل)
  final DateTime date; // تاريخ اليوم

  const HydrationState({
    required this.targetMl,
    required this.todayMl,
    required this.date,
  });

  double get pct {
    if (targetMl <= 0) return 0;
    final v = todayMl / targetMl;
    return v.clamp(0.0, 1.0);
  }
}

/// خدمة بسيطة لإدارة الهيدرَيْشن (محلية عبر SharedPreferences).
class HydrationService {
  static const _kTarget = 'hydr_target';
  static const _kDayStr = 'hydr_today_date';
  static const _kTodayMl = 'hydr_today_ml';

  final _ctrl = StreamController<HydrationState>.broadcast();

  late SharedPreferences _prefs;
  int _targetMl = 2000;
  int _todayMl = 0;
  DateTime _date = DateTime.now();

  /// لازم تنادى مرة قبل الاستخدام.
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _targetMl = _prefs.getInt(_kTarget) ?? 2000;
    _loadToday();
    _emit();
  }

  // ممكن ما نحتاج فعليًا تشغيل/إيقاف، بس بنخليهم للتماشي مع باقي الخدمات.
  void start() {}
  void stop() {}

  void dispose() {
    _ctrl.close();
  }

  // ------ واجهة عامة ------
  Stream<HydrationState> get stream => _ctrl.stream;
  int get targetMl => _targetMl;
  int get todayMl => _todayMl;

  Future<void> setTarget(int ml) async {
    _targetMl = ml.clamp(0, 100000);
    await _prefs.setInt(_kTarget, _targetMl);
    _emit();
  }

  Future<void> add(int ml) async {
    _resetIfNewDay();
    _todayMl = (_todayMl + ml).clamp(0, 1000000);
    await _prefs.setInt(_kTodayMl, _todayMl);
    _emit();
  }

  // ------ داخلية ------
  void _emit() {
    _ctrl.add(
      HydrationState(targetMl: _targetMl, todayMl: _todayMl, date: _date),
    );
  }

  void _loadToday() {
    final now = DateTime.now();
    final nowKey = _ymd(now);
    final storedKey = _prefs.getString(_kDayStr);

    if (storedKey == nowKey) {
      _todayMl = _prefs.getInt(_kTodayMl) ?? 0;
    } else {
      _todayMl = 0;
      _prefs.setString(_kDayStr, nowKey);
      _prefs.setInt(_kTodayMl, _todayMl);
    }
    _date = now;
  }

  void _resetIfNewDay() {
    final now = DateTime.now();
    final nowKey = _ymd(now);
    final storedKey = _prefs.getString(_kDayStr);
    if (storedKey != nowKey) {
      _todayMl = 0;
      _prefs.setString(_kDayStr, nowKey);
      _prefs.setInt(_kTodayMl, _todayMl);
      _date = now;
    }
  }

  String _ymd(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
