// lib/state/monitoring_service.dart
import 'dart:async';
import 'dart:convert';
import 'dart:math' show min;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../domain/activity.dart';
import '../ml/preprocessor.dart';
import '../ml/feature_extractor_unified.dart';
import '../ml/classic_classifier.dart';
import '../services/sensor_port.dart';

class ActivityEvent {
  final ActivityLabel label;
  final double confidence;
  final DateTime ts;
  const ActivityEvent(this.label, this.confidence, this.ts);
}

class MonitoringService {
  final Duration interval; // tick (e.g., 200ms..500ms) لقراءة/تنبؤ دوري
  final Preprocessor preproc; // نافذة T×6 + ready/window()
  final ISensorSource sensors; // مصدر الحساسات (حقيقي/محاكي)
  final String classicAssetPath; // 'assets/ml/classic_model.json'

  MonitoringService({
    required this.interval,
    required this.preproc,
    required this.sensors,
    this.classicAssetPath = 'assets/ml/classic_model.json',
  });

  final _ctrl = StreamController<ActivityEvent>.broadcast();
  Stream<ActivityEvent> get stream => _ctrl.stream;

  Timer? _timer;
  ClassicClassifier? _clf;
  UnifiedFeatureExtractor? _extractor;

  bool get isRunning => _timer != null;
  bool get modelReady => _clf != null && _extractor != null;

  Future<void> _ensureModelLoaded() async {
    if (_clf != null && _extractor != null) return;

    try {
      // حمِّل JSON من الأصل المُمرَّر (لا نُغيّر المسار)
      final txt = await rootBundle.loadString(classicAssetPath);
      final head = txt.substring(0, min(120, txt.length));
      debugPrint('[MODEL] loaded asset "${classicAssetPath}", head="$head"');

      final decoded = json.decode(txt);

      // أنشئ المصنّف من الـdecoded
      _clf = await ClassicClassifier.loadFromDecodedJson(decoded);

      // قراءات الميتاداتا الاختيارية (fs/gExpected)
      final meta = (decoded is Map && decoded['meta'] is Map)
          ? decoded['meta'] as Map
          : const {};
      final int fs = (meta['fs'] is num)
          ? (meta['fs'] as num).toInt()
          : preproc.fs;
      final double gExpected = (meta['gExpected'] is num)
          ? (meta['gExpected'] as num).toDouble()
          : 1.0;

      _extractor = UnifiedFeatureExtractor(
        fs: fs,
        gExpected: gExpected,
        winLen: preproc.winLen,
      );

      debugPrint(
        '[MODEL] ready: fs=$fs gExpected=$gExpected '
        'features=${_clf!.bundle.featureNames.length} classes=${_clf!.bundle.classNames.length}',
      );
    } catch (e, st) {
      debugPrint('[MODEL][ERR] failed to load "$classicAssetPath": $e');
      debugPrint('$st');
      _clf = null;
      _extractor = null;
    }
  }

  void start() {
    if (isRunning) return;

    // ابدأ تدفّق الحساسات
    sensors.start(
      fs: preproc.fs,
      requireGyro: false, // لا نفرض الجايروسكوب على الأجهزة اللي ما فيها
      onSample: (s) => preproc.push(s.ax, s.ay, s.az, s.gx, s.gy, s.gz),
      onStats: ({acc = 0, gyr = 0, sent = 0, missed = 0}) {
        debugPrint(
          '[SENS] acc=$acc gyr=$gyr sent=$sent miss=$missed ready=${preproc.ready}',
        );
      },
    );

    _timer = Timer.periodic(interval, (_) async {
      // حمّل الموديل عند أول فرصة
      if (!modelReady) {
        await _ensureModelLoaded();
      }
      if (!preproc.ready || !modelReady) return;

      // نافذة جاهزة → ميزات → تنبؤ
      final win = preproc.window(); // List<List<double>> (T×6)
      final feats = _extractor!.extract(win); // Map<String,double>
      final out = _clf!.predictFromFeatures(feats);
      _ctrl.add(ActivityEvent(out.label, out.confidence, DateTime.now()));
    });
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    sensors.stop();
  }

  Future<void> sanityCheckModelAsset() async {
    try {
      final bytes = await rootBundle.load(classicAssetPath);
      final txt = await rootBundle.loadString(classicAssetPath);
      debugPrint(
        '[ASSET] bytes=${bytes.lengthInBytes} head="${txt.substring(0, min(120, txt.length))}"',
      );
    } catch (e) {
      debugPrint('[ASSET][ERR] $e');
    }
  }

  void dispose() {
    stop();
    _ctrl.close();
  }
}
