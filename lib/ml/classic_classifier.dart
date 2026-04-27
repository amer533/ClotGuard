import 'dart:math' as math;
import '../domain/activity.dart';
import 'model_bundle.dart';

class ClassicPrediction {
  final ActivityLabel label;
  final double confidence; // 0..1
  ClassicPrediction(this.label, this.confidence);
}

class ClassicClassifier {
  final ModelBundle bundle;
  ClassicClassifier(this.bundle);

  static Future<ClassicClassifier> loadFromAsset(String assetPath) async {
    final b = await ModelBundle.loadFromAsset(assetPath);
    return ClassicClassifier(b);
  }

  static Future<ClassicClassifier> loadFromDecodedJson(dynamic decoded) async {
    final b = ModelBundle.fromDecodedJson(decoded);
    return ClassicClassifier(b);
  }

  ClassicPrediction predictFromFeatures(Map<String, double> feats) {
    final D = bundle.featureNames.length;
    final C = bundle.classNames.length;

    final x = List<double>.filled(D, 0.0);
    for (int i = 0; i < D; i++) {
      final name = bundle.featureNames[i];
      final v = feats[name] ?? 0.0;
      final mu = (i < bundle.mu.length) ? bundle.mu[i] : 0.0;
      final sg = (i < bundle.sigma.length) ? bundle.sigma[i] : 1.0;
      final nz = (sg.abs() < 1e-12) ? 1.0 : sg;
      x[i] = (v - mu) / nz;
      if (!x[i].isFinite) x[i] = 0.0;
    }

    final votes = List<int>.filled(C, 0);
    final marginsWin = List<double>.filled(C, 0.0);

    for (final svm in bundle.svms) {
      final f = svm.decision(x);
      if (f >= 0) {
        votes[svm.a] += 1;
        marginsWin[svm.a] += f.abs();
      } else {
        votes[svm.b] += 1;
        marginsWin[svm.b] += f.abs();
      }
    }

    int arg = 0;
    for (int k = 1; k < C; k++) {
      if (votes[k] > votes[arg] ||
          (votes[k] == votes[arg] && marginsWin[k] > marginsWin[arg])) {
        arg = k;
      }
    }

    final probs = _softmax(
      marginsWin.any((v) => v > 0)
          ? marginsWin
          : votes.map((v) => v.toDouble()).toList(),
    );
    final conf = probs[arg].isFinite ? probs[arg] : 0.0;

    final lblStr = bundle.classNames[arg];
    final lbl = activityLabelFromString(lblStr);
    return ClassicPrediction(lbl, conf.clamp(0.0, 1.0));
  }

  List<double> _softmax(List<double> x) {
    final m = x.reduce((a, b) => a > b ? a : b);
    double s = 0.0;
    final e = List<double>.filled(x.length, 0.0);
    for (int i = 0; i < x.length; i++) {
      e[i] = math.exp(x[i] - m);
      s += e[i];
    }
    if (s <= 0 || !s.isFinite)
      return List<double>.filled(x.length, 1.0 / x.length);
    for (int i = 0; i < x.length; i++) e[i] /= s;
    return e;
  }
}
