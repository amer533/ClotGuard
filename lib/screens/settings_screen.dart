// import 'package:shared_preferences/shared_preferences.dart';
// import 'package:flutter/material.dart';

// class SettingsScreen extends StatelessWidget {
//   const SettingsScreen({super.key});

//   Future<void> _saveAndGoHome(BuildContext context) async {
//     final sp = await SharedPreferences.getInstance();
//     await sp.setBool('setup_done_v1', true);
//     if (context.mounted) {
//       Navigator.pushReplacementNamed(context, '/home');
//     }
//   }

//   @override
//   Widget build(BuildContext context) {

//     return Scaffold(
//       appBar: AppBar(title: const Text('Settings')),
//       body: Center(
//         child: FilledButton(
//           onPressed: () => _saveAndGoHome(context),
//           child: const Text('Save & continue'),
//         ),
//       ),
//     );
//   }
// }

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _saveAndGoHome(BuildContext context) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool('setup_done_v1', true);

    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Settings saved!')));

      Navigator.pushReplacementNamed(context, '/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Complete your initial setup',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),

              FilledButton.icon(
                onPressed: () => _saveAndGoHome(context),
                icon: const Icon(Icons.check),
                label: const Text('Save & continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
