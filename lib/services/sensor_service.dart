import 'dart:async';
import 'package:sensors_plus/sensors_plus.dart';

/// عيّنة حساسات واحدة
class SensorSample {
  final double ax, ay, az, gx, gy, gz;
  final DateTime ts;
  const SensorSample(
    this.ax,
    this.ay,
    this.az,
    this.gx,
    this.gy,
    this.gz,
    this.ts,
  );
}

/// خدمة قراءة الحساسات + أخذ عينات ثابتة المعدّل fs هرتز
class SensorService {
  // اشتراكات الحساسات
  StreamSubscription<AccelerometerEvent>? _accSub;
  StreamSubscription<GyroscopeEvent>? _gyrSub;

  // مؤقت العيّنة الثابتة
  Timer? _sampler;

  // آخر أحداث
  AccelerometerEvent? _lastAcc;
  GyroscopeEvent? _lastGyr;
  DateTime? _lastAccTs, _lastGyrTs;

  // إحصاءات
  int _accCount = 0, _gyrCount = 0, _sent = 0, _miss = 0;

  // إعدادات
  int _fs = 50;
  late Duration _period;
  late Duration _staleMax; // نافذة حداثة مرِنة
  bool _requireGyro = false;

  bool get running => _sampler != null;

  void start({
    int fs = 50,
    required void Function(SensorSample) onSample,
    void Function({int acc, int gyr, int sent, int missed})? onStats,
    bool requireGyro = false,
  }) {
    if (_sampler != null) return;

    _fs = fs.clamp(1, 200);
    _period = Duration(milliseconds: (1000 / _fs).round());

    // اجعل نافذة الحداثة = 3 دورات على الأقل، لكن ليس أقل من 250ms
    final staleMs = (1000 / _fs * 3).round();
    _staleMax = Duration(milliseconds: staleMs < 250 ? 250 : staleMs);

    _requireGyro = requireGyro;

    // اشترك في التيارات (بدون اشتراط سرعة خاصة — يعمل على كل إصدارات sensors_plus)
    _accSub = accelerometerEvents.listen((e) {
      _lastAcc = e;
      _lastAccTs = DateTime.now();
      _accCount++;
    }, onError: (_) {});

    _gyrSub = gyroscopeEvents.listen((e) {
      _lastGyr = e;
      _lastGyrTs = DateTime.now();
      _gyrCount++;
    }, onError: (_) {});

    _sampler = Timer.periodic(_period, (_) {
      final now = DateTime.now();

      final accFresh =
          _lastAcc != null &&
          _lastAccTs != null &&
          now.difference(_lastAccTs!) <= _staleMax;

      final gyrFresh =
          _lastGyr != null &&
          _lastGyrTs != null &&
          now.difference(_lastGyrTs!) <= _staleMax;

      // لو اشترطنا الجيرو، لازم القراءتين يكونوا حديثين
      if (_requireGyro) {
        if (!accFresh || !gyrFresh) {
          _miss++;
          if (onStats != null && _sent % _fs == 0) {
            onStats(acc: _accCount, gyr: _gyrCount, sent: _sent, missed: _miss);
          }
          return;
        }
      } else {
        // بدون اشتراط الجيرو: يكفي تسارع حديث، والجيرو Fallback إلى أصفار
        if (!accFresh) {
          _miss++;
          if (onStats != null && _sent % _fs == 0) {
            onStats(acc: _accCount, gyr: _gyrCount, sent: _sent, missed: _miss);
          }
          return;
        }
      }

      final ax = _lastAcc!.x.toDouble();
      final ay = _lastAcc!.y.toDouble();
      final az = _lastAcc!.z.toDouble();

      final gx = gyrFresh ? _lastGyr!.x.toDouble() : 0.0;
      final gy = gyrFresh ? _lastGyr!.y.toDouble() : 0.0;
      final gz = gyrFresh ? _lastGyr!.z.toDouble() : 0.0;

      _sent++;
      onSample(SensorSample(ax, ay, az, gx, gy, gz, now));
      if (onStats != null && _sent % _fs == 0) {
        onStats(acc: _accCount, gyr: _gyrCount, sent: _sent, missed: _miss);
      }
    });
  }

  void stop() {
    _sampler?.cancel();
    _sampler = null;

    _accSub?.cancel();
    _accSub = null;
    _gyrSub?.cancel();
    _gyrSub = null;

    _lastAcc = null;
    _lastGyr = null;
    _lastAccTs = null;
    _lastGyrTs = null;

    _accCount = _gyrCount = _sent = _miss = 0;
  }

  void dispose() => stop();
}
