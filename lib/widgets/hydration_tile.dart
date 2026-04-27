import 'package:flutter/material.dart';
import '../services/hydration_service.dart';

class HydrationTile extends StatelessWidget {
  final HydrationState state;
  final VoidCallback onAdd100;
  final VoidCallback onAdd250;
  final Future<void> Function() onEditTarget;
  final VoidCallback onRemindNow;

  const HydrationTile({
    super.key,
    required this.state,
    required this.onAdd100,
    required this.onAdd250,
    required this.onEditTarget,
    required this.onRemindNow,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pct = state.pct;

    return Card(
      color: cs.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // دائرة التقدّم
            SizedBox(
              width: 66,
              height: 66,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: pct,
                    strokeWidth: 7,
                    backgroundColor: cs.surfaceVariant,
                  ),
                  Center(
                    child: Text(
                      '${(pct * 100).round()}%',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            // معلومات
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hydration',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Today: ${state.todayMl} / ${state.targetMl} ml',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: onAdd100,
                        icon: const Icon(Icons.add),
                        label: const Text('+100 ml'),
                      ),
                      FilledButton.icon(
                        onPressed: onAdd250,
                        icon: const Icon(Icons.add),
                        label: const Text('+250 ml'),
                      ),
                      OutlinedButton.icon(
                        onPressed: onEditTarget,
                        icon: const Icon(Icons.settings),
                        label: const Text('Edit target'),
                      ),
                      IconButton.filledTonal(
                        tooltip: 'Remind now',
                        onPressed: onRemindNow,
                        icon: const Icon(Icons.notifications_active_outlined),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
