import 'package:flutter/material.dart';
import '../domain/user_prefs.dart';
import '../services/prefs_service.dart';
import '../services/auth_service.dart';
import '../services/log_service.dart';
import 'home_screen.dart';
import 'sign_in_screen.dart';

class PrefsScreen extends StatefulWidget {
  const PrefsScreen({super.key, required this.initial});
  final UserPrefs initial;

  @override
  State<PrefsScreen> createState() => _PrefsScreenState();
}

class _PrefsScreenState extends State<PrefsScreen> {
  late bool _notifications;
  late int _sedentaryMin;
  late int _everyMin;
  late int _breakMin;
  late TimeOfDay _start;
  late TimeOfDay _end;
  late Set<int> _days;
  late int _dailyGoal; // جديد

  final _log = LogService();

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    _notifications = i.notificationsEnabled;
    _sedentaryMin = i.sedentaryThresholdMin;
    _everyMin = i.microbreakEveryMin;
    _breakMin = i.microbreakMin;
    _start = i.monitoringStart;
    _end = i.monitoringEnd;
    _days = Set.of(i.daysOfWeek);
    _dailyGoal = i.dailyActiveGoalMin;
  }

  Future<void> _pickTime(bool isStart) async {
    final base = isStart ? _start : _end;
    final t = await showTimePicker(context: context, initialTime: base);
    if (t != null) setState(() => isStart ? _start = t : _end = t);
  }

  Future<void> _save() async {
    final prefs = UserPrefs(
      notificationsEnabled: _notifications,
      sedentaryThresholdMin: _sedentaryMin,
      microbreakEveryMin: _everyMin,
      microbreakMin: _breakMin,
      monitoringStart: _start,
      monitoringEnd: _end,
      daysOfWeek: _days,
      dailyActiveGoalMin: _dailyGoal,
    );
    await PrefsService().save(prefs);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (route) => false,
    );
  }

  Future<void> _signOut() async {
    await AuthService().signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const SignInScreen()),
      (route) => false,
    );
  }

  Future<void> _clearToday() async {
    final now = DateTime.now();
    await _log.clearDay(DateTime(now.year, now.month, now.day));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Today logs cleared')));
  }

  Future<void> _clearAll() async {
    await _log.clearAll();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('All logs cleared')));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Preferences'),
        actions: [
          IconButton(
            onPressed: _signOut,
            icon: const Icon(Icons.logout),
            tooltip: 'Sign out',
          ),
        ],
      ),
      body: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: ListView(
          children: [
            _section(
              title: 'Monitoring schedule',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _row('Start', _fmtTime(_start), () => _pickTime(true)),
                  const SizedBox(height: 8),
                  _row('End', _fmtTime(_end), () => _pickTime(false)),
                  const SizedBox(height: 12),
                  _daysPicker(),
                ],
              ),
            ),

            const SizedBox(height: 16),

            _section(
              title: 'Sedentary protection',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sliderRow(
                    'Alert after (sitting minutes)',
                    _sedentaryMin,
                    10,
                    120,
                    (v) => setState(() => _sedentaryMin = v),
                  ),
                  _sliderRow(
                    'Microbreak every (minutes)',
                    _everyMin,
                    10,
                    120,
                    (v) => setState(() => _everyMin = v),
                  ),
                  _sliderRow(
                    'Microbreak duration (minutes)',
                    _breakMin,
                    1,
                    10,
                    (v) => setState(() => _breakMin = v),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            _section(
              title: 'Daily goal',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sliderRow(
                    'Active minutes per day',
                    _dailyGoal,
                    10,
                    180,
                    (v) => setState(() => _dailyGoal = v),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Goal counts when you are active (not sitting/laying).',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            _section(
              title: 'Notifications',
              child: SwitchListTile(
                value: _notifications,
                onChanged: (v) => setState(() => _notifications = v),
                title: const Text('Enable notifications'),
                subtitle: const Text(
                  'Remind me to take microbreaks and alert on long sitting',
                ),
              ),
            ),

            const SizedBox(height: 16),

            _section(
              title: 'Data management',
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _clearToday,
                      icon: const Icon(Icons.calendar_today),
                      label: const Text('Clear today'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _clearAll,
                      icon: const Icon(Icons.delete_forever),
                      label: const Text('Clear all'),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _save,
                child: const Text('Save & Continue'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section({required String title, required Widget child}) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    ),
  );

  Widget _row(String label, String value, VoidCallback onTap) => Row(
    children: [
      Expanded(child: Text(label)),
      TextButton(onPressed: onTap, child: Text(value)),
    ],
  );

  Widget _daysPicker() {
    final names = const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: List.generate(7, (i) {
        final d = i + 1;
        final sel = _days.contains(d);
        return ChoiceChip(
          label: Text(names[i]),
          selected: sel,
          onSelected: (_) => setState(() {
            if (sel) {
              _days.remove(d);
            } else {
              _days.add(d);
            }
          }),
        );
      }),
    );
  }

  Widget _sliderRow(
    String label,
    int value,
    int min,
    int max,
    ValueChanged<int> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$label: $value'),
        Slider(
          value: value.toDouble(),
          min: min.toDouble(),
          max: max.toDouble(),
          divisions: max - min,
          label: '$value',
          onChanged: (v) => onChanged(v.round()),
        ),
      ],
    );
  }

  String _fmtTime(TimeOfDay t) {
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final m = t.minute.toString().padLeft(2, '0');
    final p = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $p';
  }
}
