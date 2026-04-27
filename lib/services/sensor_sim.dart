// lib/services/sensor_sim.dart
import 'dart:async';
import 'dart:math';
import 'sensor_service.dart'; // لاستخدام SensorSample ونوع onStats نفسه

/// محاكي إشارات ACC/GYRO بسرعة fs (افتراضي 50Hz).
/// يطابق توقيع start/stop في SensorService ليسهل التبديل.
class SensorServiceSim {
  Timer? _tick;
  void Function(SensorSample)? _onSample;
  void Function({int acc, int gyr, int sent, int missed})? _onStats;

  int _fs = 50;
  int _sent = 0, _miss = 0, _accCnt = 0, _gyrCnt = 0;
  DateTime _lastStats = DateTime.now();

  // حالة توليد المشاهد (walking/sitting/..)
  int _phaseIdx = 0;
  double _t = 0.0;
  final _rnd = Random();

  void start({
    int fs = 50,
    bool requireGyro = false, // غير مستخدم هنا لكنه موجود لمطابقة API
    required void Function(SensorSample) onSample,
    void Function({int acc, int gyr, int sent, int missed})? onStats,
  }) {
    stop(); // لو كان شغال

    _fs = fs;
    _onSample = onSample;
    _onStats = onStats;
    _t = 0.0;
    _phaseIdx = 0;
    _sent = _miss = _accCnt = _gyrCnt = 0;
    _lastStats = DateTime.now();

    final dt = Duration(microseconds: (1e6 ~/ _fs));

    _tick = Timer.periodic(dt, (_) {
      _t += 1.0 / _fs;
      _advancePhase(); // بدّل المشهد كل فترة

      final sig = _signalAt(_t);

      // مهم: SensorSample positional (مش named)
      final sample = SensorSample(
        sig.ax,
        sig.ay,
        sig.az,
        sig.gx,
        sig.gy,
        sig.gz,
        DateTime.now(),
      );

      _onSample?.call(sample);
      _sent++;
      _accCnt++;
      _gyrCnt++;

      // أرسل إحصاءات مرة كل ثانية تقريبًا
      final now = DateTime.now();
      if (now.difference(_lastStats).inMilliseconds >= 1000) {
        _onStats?.call(acc: _accCnt, gyr: _gyrCnt, sent: _sent, missed: _miss);
        _accCnt = _gyrCnt = 0;
        _lastStats = now;
      }
    });
  }

  void stop() {
    _tick?.cancel();
    _tick = null;
  }

  /// يبدّل المشهد كل ~15 ثانية: مشي → طلوع → نزول → جلوس → وقوف → استلقاء.
  void _advancePhase() {
    final period = 15.0; // ثوانٍ لكل مشهد
    final idx = (_t ~/ period).toInt() % 6;
    _phaseIdx = idx;
  }

  /// مولّد الإشارة حسب المشهد الحالي.
  _Sig _signalAt(double t) {
    // نعمل على وحدات g (تدريبك على gExpected=1.0)
    const g = 1.0;

    // اتجاه الجاذبية حسب المشهد (للتمييز بين جلوس/وقوف/استلقاء)
    // standing: z≈1, sitting: z≈0.7 مع ميلان بسيط, laying: x≈1
    double gx0 = 0, gy0 = 0, gz0 = g;

    // اهتزاز/تذبذب ديناميكي
    double axDyn = 0, ayDyn = 0, azDyn = 0;
    double gxDyn = 0, gyDyn = 0, gzDyn = 0;

    // قليل ضجيج أبيض
    double n([double s = 0.02]) => (_rnd.nextDouble() * 2 - 1) * s;

    switch (_phaseIdx) {
      case 0: // walking
        {
          final f = 1.8; // Hz
          final A = 0.25; // g
          final w = 2 * pi * f * t;
          gz0 = g; // واقف
          azDyn = A * sin(w) + 0.05 * sin(2 * w);
          // gyro يهتز حول 2~3 rad/s
          final G = 2.5;
          gxDyn = G * sin(w);
          gyDyn = 0.6 * G * sin(w + pi / 3);
          gzDyn = 0.4 * G * sin(w + pi / 2);
        }
        break;
      case 1: // walking upstairs (أعلى تذبذب وتردد)
        {
          final f = 2.2;
          final A = 0.33;
          final w = 2 * pi * f * t;
          gz0 = g;
          azDyn = A * sin(w) + 0.06 * sin(2 * w);
          final G = 3.0;
          gxDyn = G * sin(w);
          gyDyn = 0.8 * G * sin(w + 0.7);
          gzDyn = 0.5 * G * sin(w + 1.2);
        }
        break;
      case 2: // walking downstairs (أقل قليلًا)
        {
          final f = 1.9;
          final A = 0.28;
          final w = 2 * pi * f * t;
          gz0 = g;
          azDyn = A * sin(w) + 0.04 * sin(2 * w);
          final G = 2.2;
          gxDyn = G * sin(w);
          gyDyn = 0.5 * G * sin(w + 0.5);
          gzDyn = 0.4 * G * sin(w + 1.0);
        }
        break;
      case 3: // sitting
        {
          gz0 = 0.7 * g;
          gy0 = 0.0;
          gx0 = sqrt(max(0, g * g - gz0 * gz0)); // ميلان بسيط
          // حركة صغيرة جدًا
          axDyn = n(0.01);
          ayDyn = n(0.01);
          azDyn = n(0.01);
          gxDyn = n(0.05);
          gyDyn = n(0.05);
          gzDyn = n(0.05);
        }
        break;
      case 4: // standing
        {
          gx0 = 0;
          gy0 = 0;
          gz0 = g;
          axDyn = n(0.01);
          ayDyn = n(0.01);
          azDyn = n(0.01);
          gxDyn = n(0.05);
          gyDyn = n(0.05);
          gzDyn = n(0.05);
        }
        break;
      case 5: // laying
        {
          gx0 = g;
          gy0 = 0;
          gz0 = 0;
          axDyn = n(0.01);
          ayDyn = n(0.01);
          azDyn = n(0.01);
          gxDyn = n(0.04);
          gyDyn = n(0.04);
          gzDyn = n(0.04);
        }
        break;
    }

    return _Sig(
      ax: gx0 + axDyn + n(),
      ay: gy0 + ayDyn + n(),
      az: gz0 + azDyn + n(),
      gx: gxDyn + n(0.02),
      gy: gyDyn + n(0.02),
      gz: gzDyn + n(0.02),
    );
  }
}

/// حزمة قيَم لحظية داخليًا
class _Sig {
  final double ax, ay, az, gx, gy, gz;
  _Sig({
    required this.ax,
    required this.ay,
    required this.az,
    required this.gx,
    required this.gy,
    required this.gz,
  });
}
