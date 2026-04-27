import 'dart:math';

/// نافذة ثابتة [winLen × 6] (ax, ay, az, gx, gy, gz) بمعدل fs هرتز.
/// بتعطيك نسخة منظّفة + مُطبّعة لكل قناة (z-score).
class Preprocessor {
  final int fs;
  final int winLen;
  final List<List<double>> _buf;
  int _idx = 0;
  int _count = 0;

  Preprocessor({this.fs = 50, this.winLen = 128})
    : _buf = List.generate(128, (_) => List.filled(6, 0.0), growable: false);

  bool get ready => _count >= winLen;

  /// أضف عيّنة واحدة (ست قنوات)
  void push(double ax, double ay, double az, double gx, double gy, double gz) {
    _buf[_idx][0] = ax;
    _buf[_idx][1] = ay;
    _buf[_idx][2] = az;
    _buf[_idx][3] = gx;
    _buf[_idx][4] = gy;
    _buf[_idx][5] = gz;
    _idx = (_idx + 1) % winLen;
    _count = min(_count + 1, winLen);
  }

  /// نافذة جاهزة (أقدم -> أحدث) بعد z-score لكل قناة
  List<List<double>> window() {
    final out = List<List<double>>.generate(
      winLen,
      (i) => List<double>.filled(6, 0.0),
      growable: false,
    );

    // أعد ترتيب الحلقة: (start ... end)
    final start = (_count < winLen) ? 0 : _idx;
    for (int i = 0; i < winLen; i++) {
      final src = _buf[(start + i) % winLen];
      for (int c = 0; c < 6; c++) {
        out[i][c] = src[c];
      }
    }

    // z-score per channel
    for (int c = 0; c < 6; c++) {
      double sum = 0, sum2 = 0;
      for (int i = 0; i < winLen; i++) {
        final v = out[i][c];
        sum += v;
        sum2 += v * v;
      }
      final mean = sum / winLen;
      final var_ = (sum2 / winLen) - mean * mean;
      final std = sqrt(var_.abs()) + 1e-6;
      for (int i = 0; i < winLen; i++) {
        out[i][c] = (out[i][c] - mean) / std;
      }
    }
    return out;
  }

  void reset() {
    _idx = 0;
    _count = 0;
    for (var r in _buf) {
      for (int c = 0; c < 6; c++) r[c] = 0.0;
    }
  }
}
