import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        ListTile(
          leading: Icon(Icons.person),
          title: Text('Profile (Coming soon)'),
        ),
        ListTile(
          leading: Icon(Icons.info_outline),
          title: Text('About App'),
          subtitle: Text('Elderly Med Reminder v1.0\nMade with ❤️ in Flutter'),
        ),
      ],
    );
  }
}
