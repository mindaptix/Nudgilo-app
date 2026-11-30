import 'package:flutter/material.dart';

import '../theme/nudgilo_tokens.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: NColors.canvas,
    appBar: AppBar(
      title: const Text('Settings', style: NText.h2),
      backgroundColor: Colors.transparent,
    ),
    body: const Padding(
      padding: EdgeInsets.all(20),
      child: Card(
        child: ListTile(
          leading: Icon(Icons.alarm_rounded, color: NColors.brand),
          title: Text('Spoken alarms', style: NText.label),
          subtitle: Text(
            'Manage Nudgilo’s alarm permission and volume in your phone settings.',
          ),
        ),
      ),
    ),
  );
}
