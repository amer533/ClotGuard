import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/log_service.dart';
import '../domain/activity.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _log = LogService();
  final _days = <_DayData>[];
  bool _loading = true;

  static const _labels = [
    ActivityLabel.walking,
    ActivityLabel.walkingUpstairs,
    ActivityLabel.walkingDownstairs,
    ActivityLabel.sitting,
    ActivityLabel.standing,
    ActivityLabel.laying,
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _days.clear();
    // نجلب آخر 7 أيام (الأحدث آخر عمود)
    for (int i = 6; i >= 0; i--) {
      final d = DateTime.now().subtract(Duration(days: i));
      final totals = await _log.getDayTotals(d); // ثواني لكل حركة
      // حوّل دقائق
      final minutes = {
        for (final l in _labels) l: (totals[l]! / 60).toDouble(),
      };
      _days.add(_DayData(date: d, minutesByLabel: minutes));
    }
    setState(() => _loading = false);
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

  String _dayShort(DateTime d) {
    const names = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return names[d.weekday % 7];
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Weekly Report')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Last 7 days',
                    style: TextStyle(
                      color: cs.onSurface,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: BarChart(
                      BarChartData(
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          getDrawingHorizontalLine: (v) =>
                              FlLine(color: Colors.white24, strokeWidth: 0.3),
                        ),
                        titlesData: FlTitlesData(
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 36,
                              interval: 30,
                              getTitlesWidget: (v, meta) =>
                                  Text('${v.toInt()}m'),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 24,
                              getTitlesWidget: (v, meta) {
                                final i = v.toInt();
                                if (i < 0 || i >= _days.length) {
                                  return const SizedBox.shrink();
                                }
                                return Text(_dayShort(_days[i].date));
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
                        borderData: FlBorderData(show: false),
                        barGroups: [
                          for (int i = 0; i < _days.length; i++)
                            _toGroup(i, _days[i]),
                        ],
                        barTouchData: BarTouchData(
                          enabled: true,
                          touchTooltipData: BarTouchTooltipData(
                            getTooltipItem: (group, groupIndex, rod, rodIndex) {
                              final d = _days[group.x.toInt()];
                              final item = rod.rodStackItems[rodIndex];
                              final label = _labels[rodIndex].name;
                              final value = (item.toY - item.fromY)
                                  .toStringAsFixed(1);
                              return BarTooltipItem(
                                '${_dayShort(d.date)}\n$label: $value m',
                                const TextStyle(color: Colors.white),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      for (final l in _labels)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: _colorFor(l),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(l.name, style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  BarChartGroupData _toGroup(int x, _DayData d) {
    // نراكم قيم المكدسات
    double acc = 0;
    final stacks = <BarChartRodStackItem>[];
    for (int i = 0; i < _labels.length; i++) {
      final l = _labels[i];
      final v = d.minutesByLabel[l] ?? 0;
      stacks.add(BarChartRodStackItem(acc, acc + v, _colorFor(l)));
      acc += v;
    }
    return BarChartGroupData(
      x: x,
      barRods: [
        BarChartRodData(
          toY: acc,
          rodStackItems: stacks,
          borderRadius: BorderRadius.zero,
          width: 18,
        ),
      ],
    );
  }
}

class _DayData {
  final DateTime date;
  final Map<ActivityLabel, double> minutesByLabel;
  _DayData({required this.date, required this.minutesByLabel});
}
