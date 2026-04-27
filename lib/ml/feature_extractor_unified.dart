// lib/ml/feature_extractor_unified.dart
import 'dart:math' as math;

/// Unified features = BASE (كما تدريبك الأصلي) + PLUS (إضافات محايدة)
/// الإدخال: نافذة [T × 6] بالترتيب: ax, ay, az, gx, gy, gz
class UnifiedFeatureExtractor {
  final int fs; // 50 Hz عادةً
  final double gExpected; // 1.0 أو 9.81 حسب تدريبك
  final int winLen; // 128 غالباً

  UnifiedFeatureExtractor({
    this.fs = 50,
    this.gExpected = 1.0,
    this.winLen = 128,
  });

  /// الأسماء (BASE + PLUS) — يجب أن تطابق التدريب في MATLAB
  static const List<String> featureNames = [
    // BASE
    'raw_acc_mean_x', 'raw_acc_mean_y', 'raw_acc_mean_z',
    'raw_acc_std_x', 'raw_acc_std_y', 'raw_acc_std_z',
    'raw_gravity_mag',
    'raw_gravity_cosx',
    'raw_gravity_cosy',
    'raw_gravity_cosz',
    'raw_gravity_err',
    'raw_gyro_std_x', 'raw_gyro_std_y', 'raw_gyro_std_z', 'raw_gyro_rms',
    'clean_acc_corr_xy', 'clean_acc_corr_yz', 'clean_acc_corr_zx',
    'clean_gyro_corr_xy', 'clean_gyro_corr_yz', 'clean_gyro_corr_zx',
    'clean_accMag_mean', 'clean_accMag_std', 'clean_accMag_rms',
    'clean_gyroMag_mean', 'clean_gyroMag_std', 'clean_gyroMag_rms',
    'clean_acc_domFreq',
    'clean_acc_bp_05_3',
    'clean_acc_bp_3_8',
    'clean_acc_bp_8_15',
    'clean_gyro_domFreq',
    'clean_gyro_bp_05_3',
    'clean_gyro_bp_3_8',
    'clean_gyro_bp_8_15',
    'clean_accJerk_mean', 'clean_accJerk_std', 'clean_accJerk_rms',
    'router_acc_std',
    'router_gyro_std',
    'router_jerk_rms',
    'router_specEntropy',
    'tiltPitch', 'tiltRoll', 'hvVarRatio', 'hvRmsRatio',
    // Dyn block (كما سكربت MATLAB)
    'dyn_vert_rms', 'dyn_horz_rms', 'dyn_vh_rms_ratio',
    'dyn_vert_skew', 'dyn_vert_kurt',
    'dyn_cadence_hz',
    'dyn_acf_peak',
    'dyn_step_rate',
    'dyn_step_count',
    'dyn_posFrac',
    'dyn_v_specCent', 'dyn_v_specBW', 'dyn_harmRatio',
    'dyn_gyro_x_ratio', 'dyn_gyro_y_ratio', 'dyn_gyro_z_ratio',

    'g_lp_x', 'g_lp_y', 'g_lp_z',
    'plus_dyn_cadence_guard', 'plus_dyn_harm_adapt', 'plus_dyn_regularity',
    'plus_specFlux', 'plus_v_zcr', 'plus_g_zcr',
  ];

  Map<String, double> extract(List<List<double>> window) {
    final T = window.length;
    assert(T > 0 && window[0].length == 6, 'window must be [T × 6]');

    final ax = List<double>.generate(T, (i) => window[i][0]);
    final ay = List<double>.generate(T, (i) => window[i][1]);
    final az = List<double>.generate(T, (i) => window[i][2]);
    final gx = List<double>.generate(T, (i) => window[i][3]);
    final gy = List<double>.generate(T, (i) => window[i][4]);
    final gz = List<double>.generate(T, (i) => window[i][5]);

    // --- RAW/DC gravity (means) ---
    final g_mean_x = _mean(ax);
    final g_mean_y = _mean(ay);
    final g_mean_z = _mean(az);

    final raw_acc_std_x = _std(ax);
    final raw_acc_std_y = _std(ay);
    final raw_acc_std_z = _std(az);

    final g_mag = _hypot3(g_mean_x, g_mean_y, g_mean_z) + 1e-12;
    final g_cosx = g_mean_x / g_mag;
    final g_cosy = g_mean_y / g_mag;
    final g_cosz = g_mean_z / g_mag;
    final g_err = (g_mag - gExpected).abs();

    final raw_gyro_std_x = _std(gx);
    final raw_gyro_std_y = _std(gy);
    final raw_gyro_std_z = _std(gz);
    final raw_gyro_rms = math.sqrt(
      _mean(gx.map((v) => v * v).toList()) +
          _mean(gy.map((v) => v * v).toList()) +
          _mean(gz.map((v) => v * v).toList()),
    );

    final cl_ax = _cleanHP(ax, fs);
    final cl_ay = _cleanHP(ay, fs);
    final cl_az = _cleanHP(az, fs);
    final cl_gx = _cleanHP(gx, fs);
    final cl_gy = _cleanHP(gy, fs);
    final cl_gz = _cleanHP(gz, fs);

    final acc_corr_xy = _safeCorr(cl_ax, cl_ay);
    final acc_corr_yz = _safeCorr(cl_ay, cl_az);
    final acc_corr_zx = _safeCorr(cl_az, cl_ax);

    final gyro_corr_xy = _safeCorr(cl_gx, cl_gy);
    final gyro_corr_yz = _safeCorr(cl_gy, cl_gz);
    final gyro_corr_zx = _safeCorr(cl_gz, cl_gx);

    // magnitudes (clean)
    final accMag_c = _mag3(cl_ax, cl_ay, cl_az);
    final gyroMag_c = _mag3(cl_gx, cl_gy, cl_gz);

    final clean_accMag_mean = _mean(accMag_c);
    final clean_accMag_std = _std(accMag_c);
    final clean_accMag_rms = _rms(accMag_c);

    final clean_gyroMag_mean = _mean(gyroMag_c);
    final clean_gyroMag_std = _std(gyroMag_c);
    final clean_gyroMag_rms = _rms(gyroMag_c);

    // PSD + bandpowers + dominant freq
    final psdA = _psd(accMag_c, fs);
    final psdG = _psd(gyroMag_c, fs);

    final clean_acc_domFreq = _dominantFreq(psdA.f, psdA.p, minHz: 0.3);
    final clean_acc_bp_05_3 = _bandpower(psdA.f, psdA.p, 0.5, 3.0);
    final clean_acc_bp_3_8 = _bandpower(psdA.f, psdA.p, 3.0, 8.0);
    final clean_acc_bp_8_15 = _bandpower(psdA.f, psdA.p, 8.0, 15.0);

    final clean_gyro_domFreq = _dominantFreq(psdG.f, psdG.p, minHz: 0.3);
    final clean_gyro_bp_05_3 = _bandpower(psdG.f, psdG.p, 0.5, 3.0);
    final clean_gyro_bp_3_8 = _bandpower(psdG.f, psdG.p, 3.0, 8.0);
    final clean_gyro_bp_8_15 = _bandpower(psdG.f, psdG.p, 8.0, 15.0);

    // jerk (acc magnitude)
    final accJerk = _diff(accMag_c).map((v) => v * fs).toList();
    final clean_accJerk_mean = _mean(accJerk);
    final clean_accJerk_std = _std(accJerk);
    final clean_accJerk_rms = _rms(accJerk);

    // router-like
    final router_acc_std = clean_accMag_std;
    final router_gyro_std = clean_gyroMag_std;
    final router_jerk_rms = clean_accJerk_rms;
    final router_specEntropy = _specEntropy(psdA.p);

    // posture extras
    final tiltPitch = _rad2deg(
      math.atan2(
        -g_mean_x,
        math.sqrt(g_mean_y * g_mean_y + g_mean_z * g_mean_z),
      ),
    );
    final tiltRoll = _rad2deg(
      math.atan2(g_mean_y, g_mean_z.abs() < 1e-12 ? 1e-12 : g_mean_z),
    );
    final hv = _hvRatios(ax, ay, az, g_mean_x, g_mean_y, g_mean_z);
    final hvVarRatio = hv.varRatio;
    final hvRmsRatio = hv.rmsRatio;

    // ===== Dyn block =====
    final ghx = g_mean_x / g_mag,
        ghy = g_mean_y / g_mag,
        ghz = g_mean_z / g_mag;

    // vertical & horizontal components من الـ CLEAN acc
    final v = List<double>.generate(
      T,
      (i) => ghx * cl_ax[i] + ghy * cl_ay[i] + ghz * cl_az[i],
    );
    final hx = List<double>.generate(T, (i) => cl_ax[i] - v[i] * ghx);
    final hy = List<double>.generate(T, (i) => cl_ay[i] - v[i] * ghy);
    final hz = List<double>.generate(T, (i) => cl_az[i] - v[i] * ghz);
    final h = _mag3(hx, hy, hz);

    final dyn_vert_rms = _rms(v);
    final dyn_horz_rms = _rms(h);
    final dyn_vh_rms_ratio = dyn_vert_rms / (dyn_horz_rms + 1e-12);
    final dyn_vert_skew = _skewness(v);
    final dyn_vert_kurt = _kurtosis(v);

    // ACF (lag search ~ 0.33..1.40 s)
    final Lmin = math.max((fs * 0.33).round(), 1);
    final Lmax = math.min((fs * 1.40).round(), T - 1);
    final acf = _acfCoeff(v);
    double dyn_acf_peak = 0.0;
    int bestLag = 0;
    if (acf.isNotEmpty && Lmax > Lmin) {
      double pk = -1e9;
      for (int i = Lmin; i <= Lmax; i++) {
        if (acf[i] > pk) {
          pk = acf[i];
          bestLag = i;
        }
      }
      dyn_acf_peak = pk.isFinite ? pk : 0.0;
    }
    final dyn_cadence_hz = (bestLag > 0) ? fs / bestLag : 0.0;

    // peaks (خطوات تقريبية)
    final prom = 0.1 * _std(v);
    final pks = _findPeaks(
      v,
      minDist: (0.25 * fs).round(),
      minProm: prom.isFinite ? prom : 0.0,
    );
    final dyn_step_count = pks.length.toDouble();
    final dyn_step_rate = (T / fs > 0) ? dyn_step_count / (T / fs) : 0.0;

    // positive fraction
    double pos = 0, neg = 0;
    for (final val in v) {
      if (val >= 0)
        pos += val;
      else
        neg += -val;
    }
    final dyn_posFrac = pos / (pos + neg + 1e-12);

    // vertical spectrum: centroid & bandwidth
    final psdV = _psd(v, fs);
    final maskBand = List<bool>.generate(
      psdV.f.length,
      (i) => psdV.f[i] >= 0.5 && psdV.f[i] <= 6.0,
    );
    final fBand = <double>[], pBand = <double>[];
    for (int i = 0; i < maskBand.length; i++) {
      if (maskBand[i]) {
        fBand.add(psdV.f[i]);
        pBand.add(psdV.p[i]);
      }
    }
    double dyn_v_specCent = 0.0, dyn_v_specBW = 0.0;
    if (pBand.isNotEmpty) {
      final sP = pBand.fold<double>(0.0, (s, v) => s + v);
      if (sP > 0) {
        final c = _dot(fBand, pBand) / sP;
        dyn_v_specCent = c;
        double num = 0.0;
        for (int i = 0; i < fBand.length; i++) {
          final d = fBand[i] - c;
          num += d * d * pBand[i];
        }
        dyn_v_specBW = math.sqrt(num / sP);
      }
    }

    // harmonic ratio حول f0 إذا معقول
    double dyn_harmRatio = 0.0;
    final f0 = dyn_cadence_hz;
    if (f0 > 0.5 && f0 < 6.0) {
      final bw = 0.20; // ثابت كما الأصل
      double harm = 0.0, offh = 0.0;
      for (int k = 1; k <= 3; k++) {
        harm += _bandpower(
          psdV.f,
          psdV.p,
          math.max(0.3, (k * f0 - bw)),
          k * f0 + bw,
        );
        offh += _bandpower(
          psdV.f,
          psdV.p,
          math.max(0.3, ((k + 0.5) * f0 - bw)),
          (k + 0.5) * f0 + bw,
        );
      }
      dyn_harmRatio = harm / (harm + offh + 1e-12);
    }

    // gyro axis ratios (طاقة كل محور داخل 0.5–6Hz على مجموع المحاور)
    double gxE = _axisBandEnergy(cl_gx),
        gyE = _axisBandEnergy(cl_gy),
        gzE = _axisBandEnergy(cl_gz);
    final gSum = gxE + gyE + gzE + 1e-12;
    final dyn_gyro_x_ratio = gxE / gSum;
    final dyn_gyro_y_ratio = gyE / gSum;
    final dyn_gyro_z_ratio = gzE / gSum;

    final lp_ax = _cleanLP(ax, fs);
    final lp_ay = _cleanLP(ay, fs);
    final lp_az = _cleanLP(az, fs);
    final g_lp_x = _mean(lp_ax);
    final g_lp_y = _mean(lp_ay);
    final g_lp_z = _mean(lp_az);

    final plus_dyn_regularity = dyn_acf_peak;
    double plus_dyn_cadence_guard = f0;
    if (plus_dyn_regularity < 0.2 || dyn_vert_rms < 0.05) {
      plus_dyn_cadence_guard = 0.0;
    }

    double plus_dyn_harm_adapt = 0.0;
    if (f0 > 0.5 && f0 < 6.0) {
      final bwA = math.max(0.15, 0.15 * f0);
      double hA = 0.0, oA = 0.0;
      for (int k = 1; k <= 3; k++) {
        hA += _bandpower(
          psdV.f,
          psdV.p,
          math.max(0.3, (k * f0 - bwA)),
          k * f0 + bwA,
        );
        oA += _bandpower(
          psdV.f,
          psdV.p,
          math.max(0.3, ((k + 0.5) * f0 - bwA)),
          (k + 0.5) * f0 + bwA,
        );
      }
      plus_dyn_harm_adapt = hA / (hA + oA + 1e-12);
    }

    // spectral flux (vertical)
    final Pv = psdV.p;
    double plus_specFlux = 0.0;
    if (Pv.isNotEmpty) {
      final norm = Pv.fold<double>(0.0, (s, v) => s + (v > 0 ? v : 0));
      if (norm > 0) {
        final Pn = Pv.map((v) => (v > 0 ? v : 0) / norm).toList();
        for (int i = 1; i < Pn.length; i++) {
          final d = Pn[i] - Pn[i - 1];
          if (d > 0) plus_specFlux += d;
        }
      }
    }

    // ZCRs
    double zcr(List<double> x) {
      if (x.length <= 1) return 0.0;
      final m = _mean(x);
      int crossings = 0;
      for (int i = 1; i < x.length; i++) {
        final a = x[i - 1] > m;
        final b = x[i] > m;
        if (a != b) crossings++;
      }
      return crossings / (x.length - 1);
    }

    final plus_v_zcr = zcr(v);
    final plus_g_zcr = zcr(cl_gx) + zcr(cl_gy) + zcr(cl_gz);

    final values = <double>[
      // BASE
      g_mean_x, g_mean_y, g_mean_z,
      raw_acc_std_x, raw_acc_std_y, raw_acc_std_z,
      g_mag, g_cosx, g_cosy, g_cosz, g_err,
      raw_gyro_std_x, raw_gyro_std_y, raw_gyro_std_z, raw_gyro_rms,
      acc_corr_xy, acc_corr_yz, acc_corr_zx,
      gyro_corr_xy, gyro_corr_yz, gyro_corr_zx,
      clean_accMag_mean, clean_accMag_std, clean_accMag_rms,
      clean_gyroMag_mean, clean_gyroMag_std, clean_gyroMag_rms,
      clean_acc_domFreq, clean_acc_bp_05_3, clean_acc_bp_3_8, clean_acc_bp_8_15,
      clean_gyro_domFreq,
      clean_gyro_bp_05_3,
      clean_gyro_bp_3_8,
      clean_gyro_bp_8_15,
      clean_accJerk_mean, clean_accJerk_std, clean_accJerk_rms,
      router_acc_std, router_gyro_std, router_jerk_rms, router_specEntropy,
      tiltPitch, tiltRoll, hvVarRatio, hvRmsRatio,
      // dyn
      dyn_vert_rms, dyn_horz_rms, dyn_vh_rms_ratio,
      dyn_vert_skew, dyn_vert_kurt,
      dyn_cadence_hz, dyn_acf_peak, dyn_step_rate, dyn_step_count, dyn_posFrac,
      dyn_v_specCent, dyn_v_specBW, dyn_harmRatio,
      dyn_gyro_x_ratio, dyn_gyro_y_ratio, dyn_gyro_z_ratio,
      // PLUS
      g_lp_x, g_lp_y, g_lp_z,
      plus_dyn_cadence_guard, plus_dyn_harm_adapt, plus_dyn_regularity,
      plus_specFlux, plus_v_zcr, plus_g_zcr,
    ].map(_finite).toList();

    final out = <String, double>{};
    for (int i = 0; i < featureNames.length; i++) {
      out[featureNames[i]] = values[i];
    }
    return out;
  }

  List<double> _cleanHP(List<double> x, int fs) {
    final xm = _demean(x);
    final y1 = _filtfiltHp1(xm, 0.3, fs);
    final y2 = _filtfiltHp1(y1, 0.3, fs);
    return y2;
  }

  List<double> _cleanLP(List<double> x, int fs) {
    final xm = _demean(x);
    final y1 = _filtfiltLp1(xm, 0.3, fs);
    final y2 = _filtfiltLp1(y1, 0.3, fs);
    return y2;
  }

  List<double> _filtfiltHp1(List<double> x, double fc, int fs) {
    final fw = _hp1(x, fc, fs);
    final rev = fw.reversed.toList();
    final bw = _hp1(rev, fc, fs);
    return bw.reversed.toList();
  }

  List<double> _filtfiltLp1(List<double> x, double fc, int fs) {
    final fw = _lp1(x, fc, fs);
    final rev = fw.reversed.toList();
    final bw = _lp1(rev, fc, fs);
    return bw.reversed.toList();
  }

  List<double> _hp1(List<double> x, double fc, int fs) {
    final dt = 1.0 / fs;
    final rc = 1.0 / (2 * math.pi * fc);
    final a = rc / (rc + dt);
    final y = List<double>.filled(x.length, 0.0);
    if (x.isEmpty) return y;
    y[0] = 0.0;
    for (int n = 1; n < x.length; n++) {
      y[n] = a * (y[n - 1] + x[n] - x[n - 1]);
    }
    return y;
  }

  List<double> _lp1(List<double> x, double fc, int fs) {
    final dt = 1.0 / fs;
    final rc = 1.0 / (2 * math.pi * fc);
    final a = dt / (rc + dt); // (1-a) لمعادلة HP
    final y = List<double>.filled(x.length, 0.0);
    if (x.isEmpty) return y;
    y[0] = x[0];
    for (int n = 1; n < x.length; n++) {
      y[n] = (1 - a) * y[n - 1] + a * x[n];
    }
    return y;
  }

  double _mean(List<double> x) {
    if (x.isEmpty) return 0.0;
    double s = 0.0;
    for (final v in x) s += v;
    return s / x.length;
  }

  double _var(List<double> x) {
    if (x.length <= 1) return 0.0;
    final m = _mean(x);
    double s = 0.0;
    for (final v in x) {
      final d = v - m;
      s += d * d;
    }
    return s / x.length;
  }

  double _std(List<double> x) => math.sqrt(_var(x));
  double _rms(List<double> x) {
    if (x.isEmpty) return 0.0;
    double s = 0.0;
    for (final v in x) s += v * v;
    return math.sqrt(s / x.length);
  }

  double _safeCorr(List<double> a, List<double> b) {
    final ma = _mean(a), mb = _mean(b);
    double num = 0, da = 0, db = 0;
    for (int i = 0; i < a.length; i++) {
      final xa = a[i] - ma, xb = b[i] - mb;
      num += xa * xb;
      da += xa * xa;
      db += xb * xb;
    }
    final den = math.sqrt(da * db);
    if (den == 0 || !den.isFinite) return 0.0;
    final r = num / den;
    return r.clamp(-1.0, 1.0);
  }

  List<double> _mag3(List<double> x, List<double> y, List<double> z) {
    final T = x.length;
    final out = List<double>.filled(T, 0.0);
    for (int i = 0; i < T; i++) {
      out[i] = _hypot3(x[i], y[i], z[i]);
    }
    return out;
  }

  double _hypot3(double x, double y, double z) =>
      math.sqrt(x * x + y * y + z * z);

  List<double> _demean(List<double> x) {
    final m = _mean(x);
    return x.map((v) => v - m).toList();
  }

  // PSD (DFT + Hann) — one-sided
  _PSD _psd(List<double> x, int fs) {
    final T = x.length;
    if (T == 0) return _PSD(const [], const []);
    final w = List<double>.generate(
      T,
      (n) => 0.5 * (1 - math.cos(2 * math.pi * n / (T - 1))),
    );
    final xw = List<double>.filled(T, 0.0);
    double wsum2 = 0.0;
    for (int n = 0; n < T; n++) {
      xw[n] = x[n] * w[n];
      wsum2 += w[n] * w[n];
    }
    final Nf = T ~/ 2 + 1;
    final p = List<double>.filled(Nf, 0.0);
    final f = List<double>.filled(Nf, 0.0);
    for (int k = 0; k < Nf; k++) {
      double re = 0, im = 0;
      for (int n = 0; n < T; n++) {
        final ang = -2 * math.pi * k * n / T;
        re += xw[n] * math.cos(ang);
        im += xw[n] * math.sin(ang);
      }
      double pk = (re * re + im * im) / (wsum2);
      if (k > 0 && k < Nf - 1) pk *= 2.0;
      p[k] = pk;
      f[k] = k * (fs / T);
    }
    return _PSD(f, p);
  }

  double _bandpower(List<double> f, List<double> p, double f1, double f2) {
    double s = 0.0;
    for (int i = 0; i < f.length; i++) {
      final fi = f[i];
      if (fi >= f1 && fi <= f2) s += p[i];
    }
    return s;
  }

  double _dominantFreq(List<double> f, List<double> p, {double minHz = 0.0}) {
    double bestF = 0.0, bestP = -1;
    for (int i = 0; i < f.length; i++) {
      if (f[i] < minHz) continue;
      if (p[i] > bestP) {
        bestP = p[i];
        bestF = f[i];
      }
    }
    return bestF;
  }

  double _specEntropy(List<double> p) {
    double s = 0.0;
    for (final v in p) s += (v > 0 ? v : 0);
    if (s <= 0) return 0.0;
    double H = 0.0;
    for (final v in p) {
      final q = (v > 0 ? v : 0) / s;
      if (q > 0) H += -q * math.log(q);
    }
    final Hn = H / math.log(p.length.toDouble());
    return Hn.isFinite ? Hn : 0.0;
  }

  double _rad2deg(double r) => r * 180.0 / math.pi;

  _HV _hvRatios(
    List<double> ax,
    List<double> ay,
    List<double> az,
    double gmx,
    double gmy,
    double gmz,
  ) {
    final T = ax.length;
    final gmag = _hypot3(gmx, gmy, gmz) + 1e-12;
    final ghx = gmx / gmag, ghy = gmy / gmag, ghz = gmz / gmag;
    final v = List<double>.filled(T, 0.0);
    final hmag = List<double>.filled(T, 0.0);
    for (int i = 0; i < T; i++) {
      final dot = ax[i] * ghx + ay[i] * ghy + az[i] * ghz;
      final vx = dot * ghx, vy = dot * ghy, vz = dot * ghz;
      final hx = ax[i] - vx, hy = ay[i] - vy, hz = az[i] - vz;
      v[i] = dot;
      hmag[i] = _hypot3(hx, hy, hz);
    }
    final varV = _var(v), varH = _var(hmag);
    final rmsV = _rms(v), rmsH = _rms(hmag);
    final varRatio = (varH) / (varV <= 0 ? 1e-12 : varV);
    final rmsRatio = (rmsH + 1e-12) / (rmsV + 1e-12);
    return _HV(
      varRatio.isFinite ? varRatio : 0.0,
      rmsRatio.isFinite ? rmsRatio : 0.0,
    );
  }

  List<double> _acfCoeff(List<double> x) {
    final n = x.length;
    if (n == 0) return const [];
    final m = _mean(x);
    final xm = x.map((v) => v - m).toList();
    double denom = 0.0;
    for (final v in xm) denom += v * v;
    if (denom <= 0) return List<double>.filled(n, 0.0);
    final r = List<double>.filled(n, 0.0);
    for (int lag = 0; lag < n; lag++) {
      double num = 0.0;
      for (int i = 0; i < n - lag; i++) {
        num += xm[i] * xm[i + lag];
      }
      r[lag] = num / denom;
    }
    return r;
  }

  List<int> _findPeaks(
    List<double> x, {
    required int minDist,
    required double minProm,
  }) {
    final n = x.length;
    if (n < 3) return const [];
    final peaks = <int>[];

    for (int i = 1; i < n - 1; i++) {
      if (x[i] > x[i - 1] && x[i] > x[i + 1]) {
        final pro = (x[i] - 0.5 * (x[i - 1] + x[i + 1])).abs();
        if (pro >= minProm) peaks.add(i);
      }
    }

    // enforce minDist
    final out = <int>[];
    int last = -1000000000;
    for (final p in peaks) {
      if (p - last >= minDist) {
        out.add(p);
        last = p;
      }
    }
    return out;
  }

  double _dot(List<double> a, List<double> b) {
    final n = math.min(a.length, b.length);
    double s = 0.0;
    for (int i = 0; i < n; i++) {
      s += a[i] * b[i];
    }
    return s;
  }

  double _axisBandEnergy(List<double> g) {
    final psd = _psd(g, fs);
    return _bandpower(psd.f, psd.p, 0.5, 6.0);
  }

  List<double> _diff(List<double> x) {
    if (x.length <= 1) return const [];
    final out = List<double>.filled(x.length - 1, 0.0);
    for (int i = 1; i < x.length; i++) out[i - 1] = x[i] - x[i - 1];
    return out;
  }

  double _skewness(List<double> x) {
    if (x.isEmpty) return 0.0;
    final m = _mean(x);
    double s2 = 0, s3 = 0;
    for (final v in x) {
      final d = v - m;
      s2 += d * d;
      s3 += d * d * d;
    }
    if (s2 <= 0) return 0.0;
    final n = x.length.toDouble();
    return (n / ((n - 1) * (n - 2))) * (s3 / math.pow(math.sqrt(s2 / (n)), 3));
  }

  double _kurtosis(List<double> x) {
    if (x.isEmpty) return 0.0;
    final m = _mean(x);
    double s2 = 0, s4 = 0;
    for (final v in x) {
      final d = v - m;
      s2 += d * d;
      s4 += d * d * d * d;
    }
    if (s2 <= 0) return 0.0;
    final n = x.length.toDouble();
    final g2 =
        (n * (n + 1)) /
            ((n - 1) * (n - 2) * (n - 3)) *
            (s4 / math.pow(s2 / n, 2)) -
        (3 * (n - 1) * (n - 1)) / ((n - 2) * (n - 3));
    return g2;
  }

  double _finite(double v) => (v.isNaN || v.isInfinite) ? 0.0 : v;
}

class _PSD {
  final List<double> f;
  final List<double> p;
  const _PSD(this.f, this.p);
}

class _HV {
  final double varRatio;
  final double rmsRatio;
  const _HV(this.varRatio, this.rmsRatio);
}
