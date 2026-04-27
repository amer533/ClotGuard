import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/services.dart' show rootBundle;

/// حزمة الموديل المُصدّرة من MATLAB بصيغة JSON (مرنة بالأسماء).
class ModelBundle {
  final List<String> featureNames; // ترتيب الأعمدة (D)
  final List<double> mu; // z-score μ (قد تكون أقصر من D)
  final List<double> sigma; // z-score σ (قد تكون أقصر من D)
  final List<String> classNames; // أسماء الأصناف (C)
  final List<BinarySvm> svms; // مصنّفات one-vs-one

  ModelBundle({
    required this.featureNames,
    required this.mu,
    required this.sigma,
    required this.classNames,
    required this.svms,
  });

  /// حمّل من Asset
  static Future<ModelBundle> loadFromAsset(String assetPath) async {
    final txt = await rootBundle.loadString(assetPath);
    final decoded = json.decode(txt);
    return ModelBundle.fromDecodedJson(decoded);
  }

  /// أنشئ الحزمة من كائن JSON مفكوك مسبقًا.
  static ModelBundle fromDecodedJson(dynamic jsonRoot) {
    final m = (jsonRoot is Map && jsonRoot.containsKey('Model'))
        ? jsonRoot['Model']
        : jsonRoot;

    List<String> asStrings(dynamic v) => v == null
        ? <String>[]
        : List<String>.from((v as List).map((e) => e.toString()));

    List<double> asDoubles(dynamic v) => v == null
        ? <double>[]
        : List<double>.from((v as List).map((e) => (e as num).toDouble()));

    final feats = asStrings(
      m['featureNames'] ?? m['features'] ?? m['FeatureNames'],
    );
    final mu = asDoubles(m['mu'] ?? m['mean'] ?? m['Mu']);
    final sigma = asDoubles(m['sigma'] ?? m['std'] ?? m['Sigma']);
    final classes = asStrings(
      m['classNames'] ?? m['classes'] ?? m['ClassNames'],
    );

    final svmList = (m['svm'] ?? m['Svms'] ?? m['learners'] ?? []) as List;
    final svms = svmList
        .map<BinarySvm>((e) => BinarySvm.fromJson((e as Map), classes))
        .toList();

    if (feats.isEmpty || classes.isEmpty || svms.isEmpty) {
      throw StateError('Model JSON missing features/classes/svms.');
    }

    return ModelBundle(
      featureNames: feats,
      mu: mu,
      sigma: sigma,
      classNames: classes,
      svms: svms,
    );
  }
}

/// مصنّف SVM ثنائي (one-vs-one)
class BinarySvm {
  final int a; // index of class A
  final int b; // index of class B
  final String kernel; // 'linear' | 'rbf' | 'poly'
  final double gamma; // rbf/poly
  final double coef0; // poly
  final int degree; // poly
  final List<List<double>> sv; // support vectors [nSV × D]
  final List<double> alpha; // coefficients (signed)
  final double rho; // bias

  BinarySvm({
    required this.a,
    required this.b,
    required this.kernel,
    required this.gamma,
    required this.coef0,
    required this.degree,
    required this.sv,
    required this.alpha,
    required this.rho,
  });

  factory BinarySvm.fromJson(Map j, List<String> classes) {
    int idxOf(String name) => classes.indexOf(name);

    final svRaw = (j['supportVectors'] ?? j['SV'] ?? []) as List;
    final sv = svRaw
        .map<List<double>>(
          (row) => List<double>.from(
            (row as List).map((e) => (e as num).toDouble()),
          ),
        )
        .toList();

    final alpha = List<double>.from(
      ((j['alpha'] ?? j['Alpha'] ?? []) as List).map(
        (e) => (e as num).toDouble(),
      ),
    );

    return BinarySvm(
      a: j['classA'] is int
          ? j['classA'] as int
          : idxOf(j['classA'].toString()),
      b: j['classB'] is int
          ? j['classB'] as int
          : idxOf(j['classB'].toString()),
      kernel: (j['kernel'] ?? 'linear').toString().toLowerCase(),
      gamma: ((j['gamma'] ?? j['Gamma'] ?? 0.0) as num).toDouble(),
      coef0: ((j['coef0'] ?? j['Coef0'] ?? 0.0) as num).toDouble(),
      degree: ((j['degree'] ?? j['Degree'] ?? 3) as num).toInt(),
      sv: sv,
      alpha: alpha,
      rho: ((j['rho'] ?? j['bias'] ?? 0.0) as num).toDouble(),
    );
  }

  /// f(x) = sum_i alpha_i * K(x, sv_i) + rho
  double decision(List<double> x) {
    double sum = 0.0;
    for (var i = 0; i < sv.length; i++) {
      sum += alpha[i] * _kernel(x, sv[i]);
    }
    return sum + rho;
  }

  double _kernel(List<double> x, List<double> y) {
    switch (kernel) {
      case 'rbf':
        double d2 = 0.0;
        final n = (x.length < y.length) ? x.length : y.length;
        for (var i = 0; i < n; i++) {
          final d = x[i] - y[i];
          d2 += d * d;
        }
        return math.exp(-gamma * d2);
      case 'poly':
        double dot = 0.0;
        final n = (x.length < y.length) ? x.length : y.length;
        for (var i = 0; i < n; i++) {
          dot += x[i] * y[i];
        }
        return math.pow(gamma * dot + coef0, degree).toDouble();
      default: // linear
        double dot = 0.0;
        final n = (x.length < y.length) ? x.length : y.length;
        for (var i = 0; i < n; i++) {
          dot += x[i] * y[i];
        }
        return dot;
    }
  }
}
