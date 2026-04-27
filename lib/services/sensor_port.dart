import 'sensor_service.dart';
import 'sensor_sim.dart';

typedef OnStats = void Function({int acc, int gyr, int sent, int missed});

/// واجهة موحّدة لمصدر عينات الحساسات (حقيقي أو محاكي)
abstract class ISensorSource {
  void start({
    int fs = 50,
    bool requireGyro = false,
    required void Function(SensorSample) onSample,
    OnStats? onStats,
  });

  void stop();
}

/// محوّل للمصدر الحقيقي
class RealSensorSource implements ISensorSource {
  final SensorService svc;
  RealSensorSource(this.svc);

  @override
  void start({
    int fs = 50,
    bool requireGyro = false,
    required void Function(SensorSample) onSample,
    OnStats? onStats,
  }) {
    svc.start(
      fs: fs,
      requireGyro: requireGyro,
      onSample: onSample,
      onStats: onStats,
    );
  }

  @override
  void stop() => svc.stop();
}

/// محوّل للمصدر المُحاكى
class SimSensorSource implements ISensorSource {
  final SensorServiceSim sim;
  SimSensorSource(this.sim);

  @override
  void start({
    int fs = 50,
    bool requireGyro = false,
    required void Function(SensorSample) onSample,
    OnStats? onStats,
  }) {
    sim.start(
      fs: fs,
      requireGyro: requireGyro,
      onSample: onSample,
      onStats: onStats,
    );
  }

  @override
  void stop() => sim.stop();
}
