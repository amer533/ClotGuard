// lib/widgets/risk_coach_sheet.dart
import 'dart:async';
import 'package:flutter/material.dart';

class CoachExercise {
  final String id;
  final String title;
  final int seconds;
  final IconData icon;
  final List<String> steps;
  const CoachExercise({
    required this.id,
    required this.title,
    required this.seconds,
    required this.icon,
    required this.steps,
  });
}

const kExercises = <CoachExercise>[
  CoachExercise(
    id: 'ankle',
    title: 'Ankle pumps',
    seconds: 60,
    icon: Icons.directions_walk,
    steps: ['Sit/stand', 'Move ankles up/down rhythmically'],
  ),
  CoachExercise(
    id: 'calf',
    title: 'Calf raises',
    seconds: 90,
    icon: Icons.fitness_center,
    steps: ['Stand', 'Raise heels then lower slowly', 'Repeat steadily'],
  ),
  CoachExercise(
    id: 'march',
    title: 'March in place',
    seconds: 60,
    icon: Icons.directions_run,
    steps: ['Lift knees alternately', 'Keep breathing', 'Light pace'],
  ),
  CoachExercise(
    id: 'toe',
    title: 'Toe raises',
    seconds: 45,
    icon: Icons.accessibility_new,
    steps: ['Stand', 'Lift toes (heels down)', 'Repeat steadily'],
  ),
];

class RiskCoachSheet extends StatefulWidget {
  final CoachExercise? initial;
  const RiskCoachSheet({super.key, this.initial});

  @override
  State<RiskCoachSheet> createState() => _RiskCoachSheetState();
}

class _RiskCoachSheetState extends State<RiskCoachSheet> {
  late CoachExercise _current;
  Timer? _t;
  int _left = 0;

  @override
  void initState() {
    super.initState();
    _current = widget.initial ?? kExercises.first;
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _start() {
    _t?.cancel();
    setState(() => _left = _current.seconds);
    _t = Timer.periodic(const Duration(seconds: 1), (tm) {
      if (_left <= 1) {
        tm.cancel();
        if (mounted) {
          setState(() => _left = 0);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Great job! ✅')));
          Navigator.of(context).maybePop();
        }
      } else {
        setState(() => _left -= 1);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 4,
              width: 48,
              decoration: BoxDecoration(
                color: cs.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.health_and_safety, color: cs.primary),
                const SizedBox(width: 8),
                const Text(
                  'Risk coach',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
                const Spacer(),
                if (_left > 0)
                  Text(
                    '$_left s',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // اختيار التمرين
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: kExercises.map((e) {
                final sel = e.id == _current.id;
                return ChoiceChip(
                  label: Text(e.title),
                  selected: sel,
                  onSelected: (_) => setState(() => _current = e),
                );
              }).toList(),
            ),

            const SizedBox(height: 12),
            ListTile(
              leading: Icon(_current.icon, size: 32),
              title: Text(
                _current.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text('${_current.seconds}s routine'),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              tileColor: cs.surfaceContainerHighest,
            ),
            const SizedBox(height: 8),

            // خطوات
            Align(
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _current.steps
                    .map(
                      (s) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            const Icon(Icons.check_circle, size: 16),
                            const SizedBox(width: 8),
                            Flexible(child: Text(s)),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),

            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _start,
                icon: const Icon(Icons.play_arrow),
                label: Text(
                  _left == 0 ? 'Start ${_current.seconds}s' : 'Resume',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showRiskCoach(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (_) => const RiskCoachSheet(),
  );
}
