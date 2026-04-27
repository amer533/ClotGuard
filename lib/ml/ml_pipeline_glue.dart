import '../domain/activity.dart';
import '../services/sensor_service.dart';
import 'preprocessor.dart';
import 'feature_extractor_unified.dart';
import 'classic_classifier.dart';

class MLPrediction {
  final ActivityLabel label;
  final double confidence; // 0..1
  final DateTime ts;
  MLPrediction(this.label, this.confidence, this.ts);
}

class MLPipelineGlue {
  final SensorService sensors;
  final Preprocessor pre;
  final UnifiedFeatureExtractor extractor;
  final ClassicClassifier clf;

  final void Function(MLPrediction pred)? onPrediction;
  final void Function({int acc, int gyr, int sent, int missed})? onStats;

  MLPipelineGlue({
    required this.sensors,
    required this.pre,
    required this.extractor,
    required this.clf,
    this.onPrediction,
    this.onStats,
  });

  void start({int fs = 50, bool accelInG = false, bool requireGyro = false}) {
    sensors.start(
      fs: fs,
      requireGyro: requireGyro,
      onSample: (s) {
        final ax = accelInG ? (s.ax / 9.80665) : s.ax;
        final ay = accelInG ? (s.ay / 9.80665) : s.ay;
        final az = accelInG ? (s.az / 9.80665) : s.az;

        pre.push(ax, ay, az, s.gx, s.gy, s.gz);

        if (pre.ready) {
          final window = pre.window();
          final feats = extractor.extract(window);
          final out = clf.predictFromFeatures(feats);
          onPrediction?.call(MLPrediction(out.label, out.confidence, s.ts));
        }
      },
      onStats: onStats,
    );
  }

  void stop() => sensors.stop();
  void dispose() => stop();
}
