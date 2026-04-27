import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../ml/preprocessor.dart';
import '../domain/activity.dart';
import '../domain/user_prefs.dart';

import '../state/monitoring_service.dart';

import '../services/prefs_service.dart';
import '../services/log_service.dart';
import '../services/risk_engine.dart';
import '../services/sensor_service.dart';
import '../services/sensor_sim.dart';
import '../services/sensor_port.dart';

import '../widgets/risk_coach_sheet.dart';
import 'prefs_screen.dart';
import 'reports_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  // -------- Services --------
  late MonitoringService _mon;
  final _log = LogService();
  StreamSubscription<ActivityEvent>? _sub;
  final _preproc = Preprocessor(fs: 50, winLen: 128);
  final _sensorsReal = SensorService();
  final _sensorsSim = SensorServiceSim();

  bool _useSim = false;

  // -------- UI/monitoring state --------
  bool _monitoring = false;
  ActivityLabel? _current;
  double _confidence = 0.0;

  // -------- Daily stats --------
  Duration _todayActive = Duration.zero;
  Duration _todaySedentary = Duration.zero;
  Duration _sedentaryStreak = Duration.zero;

  int _microbreaks = 0;
  int _alerts = 0;
  bool _alertRaisedForThisStreak = false;

  UserPrefs _prefs = UserPrefs.defaults();
  Duration _sedentaryThreshold = const Duration(minutes: 30);
  Timer? _clock;
  int _minutesSinceLastBreak = 0;

  DateTime? _lastCoachAt;

  final Duration _tick = const Duration(seconds: 2);

  final Map<ActivityLabel, int> _minuteAccum = {
    for (final l in ActivityLabel.values) l: 0,
  };

  int _windowMinutes = 60;
  int _smooth = 1;
  final Map<ActivityLabel, List<double>> _seriesPct = {
    for (final l in ActivityLabel.values) l: <double>[],
  };

  static const Set<ActivityLabel> _sedentarySet = {
    ActivityLabel.sitting,
    ActivityLabel.laying,
  };

  @override
  void initState() {
    super.initState();
    sanityCheckModelAsset();
    _recreateMonitoring();
    _loadPrefs(); // ✅ تحميل التفضيلات وتشغيل ساعة الدقيقة من البداية
  }

  @override
  void dispose() {
    _sub?.cancel();
    _mon.dispose();
    _clock?.cancel();
    super.dispose();
  }

  // ===== recreate Monitoring pipeline =====
  void _recreateMonitoring() {
    try {
      _mon.dispose();
    } catch (_) {}
    final ISensorSource port = _useSim
        ? SimSensorSource(_sensorsSim)
        : RealSensorSource(_sensorsReal);

    _mon = MonitoringService(
      interval: _tick,
      preproc: _preproc,
      sensors: port,
      classicAssetPath: 'assets/ml/classic_model.json',
    );
    setState(() {});
  }

  // -------- Load prefs & start minute clock --------
  Future<void> _loadPrefs() async {
    final p = await PrefsService().load();
    setState(() {
      _prefs = p;
      _sedentaryThreshold = Duration(minutes: p.sedentaryThresholdMin);
    });

    _clock?.cancel();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => _onMinuteTick());
    _onMinuteTick();
  }

  void _onMinuteTick() {
    final now = DateTime.now();
    final within = _isWithinSchedule(now, _prefs);

    if (within && !_monitoring) {
      _startMonitoring();
    } else if (!within && _monitoring) {
      _stopMonitoring();
      _minutesSinceLastBreak = 0;
      _resetMinuteAccum();
      return;
    }

    if (_monitoring && within) {
      _minutesSinceLastBreak += 1;

      if (_minutesSinceLastBreak >= _prefs.microbreakEveryMin &&
          _isSedentary(_current)) {
        _showSnack('Time for a ${_prefs.microbreakMin} min microbreak');
        _minutesSinceLastBreak = 0;
      }

      _finalizeOneMinute(now);
    } else {
      _minutesSinceLastBreak = 0;
      _resetMinuteAccum();
    }
  }

  bool _isWithinSchedule(DateTime now, UserPrefs p) {
    if (!p.daysOfWeek.contains(now.weekday)) return false;
    final minsNow = now.hour * 60 + now.minute;
    final minsStart = p.monitoringStart.hour * 60 + p.monitoringStart.minute;
    final minsEnd = p.monitoringEnd.hour * 60 + p.monitoringEnd.minute;
    if (minsStart == minsEnd) return true;
    if (minsStart < minsEnd) return minsNow >= minsStart && minsNow < minsEnd;
    return minsNow >= minsStart || minsNow < minsEnd;
  }

  void _toggle() => _monitoring ? _stopMonitoring() : _startMonitoring();

  void _startMonitoring() {
    if (_monitoring) return;
    _mon.start();
    _sub = _mon.stream.listen(
      _onEvent,
      // 🔧 إصلاح الخطأ: استخدمنا debugPrint بدل _log.e لأن LogService ما فيه e()
      onError: (e, st) => debugPrint('[HOME] stream error: $e'),
    );
    setState(() => _monitoring = true);
  }

  void _stopMonitoring() {
    _sub?.cancel();
    _sub = null;
    _mon.stop();
    setState(() => _monitoring = false);
  }

  void _onEvent(ActivityEvent e) {
    final wasSedentary = _isSedentary(_current);
    _minuteAccum[e.label] = (_minuteAccum[e.label] ?? 0) + _tick.inSeconds;

    setState(() {
      _current = e.label;
      _confidence = e.confidence;
      final isSedentaryNow = _isSedentary(e.label);

      if (isSedentaryNow) {
        _todaySedentary += _tick;
        _sedentaryStreak += _tick;
        if (_sedentaryStreak >= _sedentaryThreshold &&
            !_alertRaisedForThisStreak) {
          _alerts += 1;
          _alertRaisedForThisStreak = true;
          _showSnack('Sedentary alert: exceed ${_fmtDur(_sedentaryThreshold)}');
        }
      } else {
        _todayActive += _tick;
        if (wasSedentary && _alertRaisedForThisStreak) {
          _microbreaks += 1;
          _minutesSinceLastBreak = 0;
          _showSnack('Microbreak recorded 👟');
          _maybeShowCoach(reason: 'microbreak');
        }
        _sedentaryStreak = Duration.zero;
        _alertRaisedForThisStreak = false;
      }
    });

    _checkDailyGoalCongrats();
  }

  bool _isSedentary(ActivityLabel? l) => l != null && _sedentarySet.contains(l);

  double get _riskPct {
    if (_sedentaryThreshold.inSeconds == 0) return 0;
    final r = _sedentaryStreak.inSeconds / _sedentaryThreshold.inSeconds;
    return r.clamp(0, 1).toDouble();
  }

  Future<void> _finalizeOneMinute(DateTime now) async {
    final totalSecs = _minuteAccum.values.fold<int>(0, (a, b) => a + b);
    if (totalSecs <= 0) return;

    await _log.addMinuteBucket(
      DateTime(now.year, now.month, now.day),
      Map<ActivityLabel, int>.from(_minuteAccum),
    );

    for (final l in ActivityLabel.values) {
      final secs = _minuteAccum[l]!;
      final pct = totalSecs == 0 ? 0.0 : (100.0 * secs / totalSecs);
      final list = _seriesPct[l]!;
      list.add(pct.isNaN ? 0.0 : pct);
      while (list.length > _windowMinutes) list.removeAt(0);
    }

    _resetMinuteAccum();
    if (mounted) setState(() {});
  }

  void _resetMinuteAccum() {
    for (final l in ActivityLabel.values) {
      _minuteAccum[l] = 0;
    }
  }

  Future<void> _checkDailyGoalCongrats() async {
    final goal = _prefs.dailyActiveGoalMin;
    final mins = _todayActive.inMinutes;
    if (mins < goal) return;
    final now = DateTime.now();
    final key = 'goal_done_${now.year}-${now.month}-${now.day}';
    final sp = await SharedPreferences.getInstance();
    if (sp.getBool(key) == true) return;
    await sp.setBool(key, true);
    if (mounted) _showSnack('Great job! Daily active goal reached 🎉');
  }

  // ===================== UI =====================
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final waiting = _monitoring && (!_preproc.ready || !_mon.modelReady);

    final statusText = !_monitoring
        ? 'Tap Start'
        : !_preproc.ready
        ? 'Warming up sensors…'
        : !_mon.modelReady
        ? 'Loading model…'
        : (_current == null
              ? 'Waiting for first prediction…'
              : _labelText(_current));

    return Scaffold(
      appBar: AppBar(
        title: const Text('ClotGuard'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Reports',
            icon: const Icon(Icons.insights),
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const ReportsScreen())),
          ),
          IconButton(
            tooltip: 'Preferences',
            icon: const Icon(Icons.settings),
            onPressed: _openPrefs,
          ),
        ],
      ),
      body: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: ListView(
          children: [
            // Banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [cs.primary, cs.secondary],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.health_and_safety, color: Colors.black87),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Your health companion\n'
                      'Schedule: ${_fmtRange(_prefs.monitoringStart, _prefs.monitoringEnd)}',
                      style: const TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.black.withOpacity(0.1),
                      foregroundColor: Colors.black87,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                    onPressed: _toggle,
                    child: Text(_monitoring ? 'Stop' : 'Start'),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            _card(
              child: Row(
                children: [
                  const Icon(Icons.developer_mode, size: 20),
                  const SizedBox(width: 8),
                  const Text('Source:'),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Live sensors'),
                    selected: !_useSim,
                    onSelected: (s) {
                      if (!s) return;
                      setState(() => _useSim = false);
                      final wasRunning = _monitoring;
                      if (wasRunning) _stopMonitoring();
                      _recreateMonitoring();
                      if (wasRunning) _startMonitoring();
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Simulator'),
                    selected: _useSim,
                    onSelected: (s) {
                      if (!s) return;
                      setState(() => _useSim = true);
                      final wasRunning = _monitoring;
                      if (wasRunning) _stopMonitoring();
                      _recreateMonitoring();
                      if (wasRunning) _startMonitoring();
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Current status
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: cs.secondaryContainer,
                      child: waiting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 3),
                            )
                          : Icon(
                              _iconFor(_current),
                              color: cs.onSecondaryContainer,
                              size: 28,
                            ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Current status',
                            style: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            statusText,
                            style: TextStyle(
                              color: cs.onSurface,
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (_monitoring && !waiting && _current != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Confidence: ${(_confidence * 100).toStringAsFixed(0)}%',
                              style: TextStyle(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Summary + Goal
            Row(
              children: [
                Expanded(
                  child: _card(
                    child: _labelValue(
                      'Sedentary streak',
                      _fmtDur(_sedentaryStreak),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label('Today summary'),
                        const SizedBox(height: 8),
                        Text(
                          '$_microbreaks microbreaks • $_alerts alert',
                          style: TextStyle(
                            color: cs.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _label('Daily active goal'),
                        const SizedBox(height: 6),
                        _goalBar(),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Risk gauge
            _card(
              child: Row(
                children: [
                  Builder(
                    builder: (context) {
                      final score = _riskScore();
                      return _ring(score / 100.0, label: '$score');
                    },
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final score = _riskScore();
                        final label = RiskEngine.label(score);
                        final tip = RiskEngine.tip(score);
                        final color = score < 33
                            ? Colors.tealAccent.shade200
                            : (score < 66
                                  ? Colors.amberAccent
                                  : Colors.redAccent);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Sedentary risk: $label',
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '$tip\nThreshold: ${_fmtDur(_sedentaryThreshold)}  •  Streak: ${_fmtDur(_sedentaryStreak)}',
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: _openCoach,
                                  icon: const Icon(Icons.fitness_center),
                                  label: const Text('Start coach'),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // Activity mix + controls
            _card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Activity mix'),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _chip<int>('30m', 30, _windowMinutes, _setWindow),
                      _chip<int>('60m', 60, _windowMinutes, _setWindow),
                      _chip<int>('120m', 120, _windowMinutes, _setWindow),
                      const SizedBox(width: 12),
                      _chip<int>('Smooth OFF', 1, _smooth, _setSmooth),
                      _chip<int>('Smooth ×3', 3, _smooth, _setSmooth),
                      _chip<int>('Smooth ×5', 5, _smooth, _setSmooth),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(height: 220, child: _activityChart(context)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    children: [
                      _legendDot(_colorFor(ActivityLabel.walking), 'Walking'),
                      _legendDot(
                        _colorFor(ActivityLabel.walkingUpstairs),
                        'Upstairs',
                      ),
                      _legendDot(
                        _colorFor(ActivityLabel.walkingDownstairs),
                        'Downstairs',
                      ),
                      _legendDot(_colorFor(ActivityLabel.sitting), 'Sitting'),
                      _legendDot(_colorFor(ActivityLabel.standing), 'Standing'),
                      _legendDot(_colorFor(ActivityLabel.laying), 'Laying'),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 80),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _toggle,
        icon: Icon(_monitoring ? Icons.pause : Icons.play_arrow),
        label: Text(_monitoring ? 'Stop monitoring' : 'Start monitoring'),
      ),
    );
  }

  // ===================== Helpers =====================

  Widget _card({required Widget child}) => Card(
    child: Padding(padding: const EdgeInsets.all(16), child: child),
  );

  Widget _labelValue(String title, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label(title),
      const SizedBox(height: 8),
      Text(
        value,
        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
      ),
    ],
  );

  Widget _label(String t) => Builder(
    builder: (context) => Text(
      t,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _ring(double value, {required String label}) => SizedBox(
    width: 72,
    height: 72,
    child: Stack(
      alignment: Alignment.center,
      children: [
        CircularProgressIndicator(
          value: value.clamp(0, 1),
          strokeWidth: 8,
          valueColor: AlwaysStoppedAnimation(Colors.tealAccent.shade200),
          backgroundColor: Theme.of(context).dividerTheme.color,
        ),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      ],
    ),
  );

  Widget _goalBar() {
    final double goal = _prefs.dailyActiveGoalMin.toDouble();
    final double raw = _todayActive.inMinutes.toDouble();
    final double val = raw.clamp(0.0, goal);
    final double pct = (goal == 0.0) ? 0.0 : (val / goal);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(value: pct),
        const SizedBox(height: 4),
        Text('${val.toStringAsFixed(0)} / ${goal.toStringAsFixed(0)} min'),
      ],
    );
  }

  String _fmtDur(Duration d) {
    final m = d.inMinutes;
    if (m < 60) return '${m}m';
    final h = d.inHours;
    final rm = m % 60;
    return '${h}h ${rm}m';
  }

  String _fmtRange(TimeOfDay a, TimeOfDay b) =>
      '${_fmtTime(a)} – ${_fmtTime(b)}';

  String _fmtTime(TimeOfDay t) {
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final m = t.minute.toString().padLeft(2, '0');
    final p = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $p';
  }

  IconData _iconFor(ActivityLabel? l) {
    switch (l) {
      case ActivityLabel.walking:
        return Icons.directions_walk;
      case ActivityLabel.walkingUpstairs:
        return Icons.stairs;
      case ActivityLabel.walkingDownstairs:
        return Icons.stairs_outlined;
      case ActivityLabel.sitting:
        return Icons.event_seat;
      case ActivityLabel.standing:
        return Icons.accessibility_new;
      case ActivityLabel.laying:
        return Icons.bed;
      default:
        return Icons.help_outline;
    }
  }

  String _labelText(ActivityLabel? l) {
    switch (l) {
      case ActivityLabel.walking:
        return 'Walking';
      case ActivityLabel.walkingUpstairs:
        return 'WalkingUpstairs';
      case ActivityLabel.walkingDownstairs:
        return 'WalkingDownstairs';
      case ActivityLabel.sitting:
        return 'Sitting';
      case ActivityLabel.standing:
        return 'Standing';
      case ActivityLabel.laying:
        return 'Laying';
      default:
        return 'Unknown';
    }
  }

  void _openPrefs() async {
    final curr = await PrefsService().load();
    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => PrefsScreen(initial: curr)));
    _loadPrefs();
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Widget _activityChart(BuildContext context) {
    final bars = <LineChartBarData>[];

    for (final l in ActivityLabel.values) {
      final data = _seriesPct[l]!;
      final used = (_smooth > 1) ? _movingAvg(data, _smooth) : data;
      final spots = <FlSpot>[
        for (int i = 0; i < used.length; i++) FlSpot(i.toDouble(), used[i]),
      ];
      bars.add(
        LineChartBarData(
          spots: spots,
          isCurved: true,
          barWidth: 2.2,
          color: _colorFor(l),
          dotData: const FlDotData(show: false),
          belowBarData: BarAreaData(show: false),
        ),
      );
    }

    final maxX = (_seriesPct[ActivityLabel.walking]!.length - 1).toDouble();
    final interval = _windowMinutes >= 120 ? 30 : 15;

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: 100,
        minX: 0,
        maxX: maxX < 0 ? 0 : maxX,
        gridData: FlGridData(
          show: true,
          horizontalInterval: 25,
          getDrawingHorizontalLine: (v) =>
              FlLine(strokeWidth: 0.3, color: Colors.white24),
          drawVerticalLine: false,
        ),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              interval: 25,
              getTitlesWidget: (v, _) => Text('${v.toInt()}%'),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: interval.toDouble(),
              getTitlesWidget: (v, _) {
                if (maxX <= 0) return const SizedBox.shrink();
                final minutesAgo = (maxX - v).round();
                return Text(minutesAgo % interval == 0 ? '${minutesAgo}m' : '');
              },
            ),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
        ),
        lineTouchData: const LineTouchData(enabled: true),
        borderData: FlBorderData(show: false),
        lineBarsData: bars,
      ),
    );
  }

  int _riskScore() {
    return RiskEngine.compute(
      sedentaryStreak: _sedentaryStreak,
      threshold: _sedentaryThreshold,
      sedentaryMinToday: _todaySedentary.inMinutes,
      activeMinToday: _todayActive.inMinutes,
      dailyGoal: _prefs.dailyActiveGoalMin,
    );
  }

  List<double> _movingAvg(List<double> data, int k) {
    if (data.length <= 2 || k <= 1) return List<double>.from(data);
    final out = <double>[];
    double sum = 0;
    final q = <double>[];
    for (final v in data) {
      q.add(v);
      sum += v;
      if (q.length > k) sum -= q.removeAt(0);
      out.add(sum / q.length);
    }
    return out;
  }

  Color _colorFor(ActivityLabel l) {
    switch (l) {
      case ActivityLabel.walking:
        return Colors.tealAccent;
      case ActivityLabel.walkingUpstairs:
        return Colors.lightBlueAccent;
      case ActivityLabel.walkingDownstairs:
        return Colors.blueGrey;
      case ActivityLabel.sitting:
        return Colors.orangeAccent;
      case ActivityLabel.standing:
        return Colors.purpleAccent;
      case ActivityLabel.laying:
        return Colors.redAccent;
    }
  }

  Widget _legendDot(Color c, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(label, style: const TextStyle(fontSize: 12)),
    ],
  );

  Widget _chip<T>(String label, T value, T current, ValueChanged<T> onTap) {
    final selected = value == current;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(value),
    );
  }

  void _setWindow(int minutes) {
    setState(() {
      _windowMinutes = minutes;
      for (final l in ActivityLabel.values) {
        final list = _seriesPct[l]!;
        while (list.length > _windowMinutes) list.removeAt(0);
      }
    });
  }

  void _setSmooth(int k) => setState(() => _smooth = k);

  void _openCoach() => showRiskCoach(context);

  void _maybeShowCoach({String? reason}) {
    final now = DateTime.now();
    if (_lastCoachAt != null && now.difference(_lastCoachAt!).inMinutes < 20) {
      return;
    }
    final score = _riskScore();
    if (reason == 'microbreak' || score >= 66) {
      _lastCoachAt = now;
      if (mounted) showRiskCoach(context);
    }
  }

  Future<void> sanityCheckModelAsset() async {
    try {
      final bytes = await rootBundle.load('assets/ml/classic_model.json');
      debugPrint('[ASSET] model bytes = ${bytes.lengthInBytes}');
      final txt = await rootBundle.loadString('assets/ml/classic_model.json');
      debugPrint('[ASSET] head = ${txt.substring(0, min(120, txt.length))}');
    } catch (e) {
      debugPrint('[ASSET][ERR] $e');
    }
  }
}
