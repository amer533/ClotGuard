import 'package:flutter/material.dart';
import '../services/sensor_service.dart';

class SensorsProbeScreen extends StatefulWidget {
  const SensorsProbeScreen({super.key});
  @override
  State<SensorsProbeScreen> createState() => _SensorsProbeScreenState();
}

class _SensorsProbeScreenState extends State<SensorsProbeScreen> {
  final _svc = SensorService();
  SensorSample? _last;
  String _stats = 'acc=0 gyr=0 sent=0 miss=0';
  int _fs = 50;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _svc.start(
      fs: _fs,
      requireGyro: false, // خلّيه false للتأكد حتى لو جهازك بلا Gyro
      onSample: (s) => setState(() => _last = s),
      onStats: ({acc = 0, gyr = 0, sent = 0, missed = 0}) {
        setState(() => _stats = 'acc=$acc gyr=$gyr sent=$sent miss=$missed');
      },
    );
  }

  @override
  void dispose() {
    _svc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _last;
    return Scaffold(
      appBar: AppBar(title: const Text('Sensors Probe')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: DefaultTextStyle(
          style: const TextStyle(fontSize: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Stats: $_stats'),
              const SizedBox(height: 12),
              if (s == null)
                const Text('Waiting for samples... move the phone.'),
              if (s != null) ...[
                Text(
                  'ax=${s.ax.toStringAsFixed(3)}  ay=${s.ay.toStringAsFixed(3)}  az=${s.az.toStringAsFixed(3)}',
                ),
                Text(
                  'gx=${s.gx.toStringAsFixed(3)}  gy=${s.gy.toStringAsFixed(3)}  gz=${s.gz.toStringAsFixed(3)}',
                ),
                Text('ts=${s.ts.toIso8601String()}'),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  const Text('fs: '),
                  DropdownButton<int>(
                    value: _fs,
                    items: const [25, 50, 100]
                        .map(
                          (v) =>
                              DropdownMenuItem(value: v, child: Text('$v Hz')),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _fs = v);
                      _svc.stop();
                      _start();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
