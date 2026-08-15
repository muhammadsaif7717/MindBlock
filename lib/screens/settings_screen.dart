import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/theme_provider.dart';
import '../services/auth_service.dart';
import 'login_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  bool _strictFocusEnabled = true;
  bool _dailyReminders = false;

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final authService = context.watch<AuthService>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        centerTitle: true,
      ),
      body: ListView(
        children: [
          // Appearance Section
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
            child: Text(
              'Appearance',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          RadioListTile<ThemeMode>(
            title: const Text('System Default'),
            value: ThemeMode.system,
            groupValue: themeProvider.themeMode,
            activeColor: Theme.of(context).colorScheme.primary,
            onChanged: (ThemeMode? value) {
              if (value != null) themeProvider.setThemeMode(value);
            },
          ),
          RadioListTile<ThemeMode>(
            title: const Text('Light Mode'),
            value: ThemeMode.light,
            groupValue: themeProvider.themeMode,
            activeColor: Theme.of(context).colorScheme.primary,
            onChanged: (ThemeMode? value) {
              if (value != null) themeProvider.setThemeMode(value);
            },
          ),
          RadioListTile<ThemeMode>(
            title: const Text('Dark Mode'),
            value: ThemeMode.dark,
            groupValue: themeProvider.themeMode,
            activeColor: Theme.of(context).colorScheme.primary,
            onChanged: (ThemeMode? value) {
              if (value != null) themeProvider.setThemeMode(value);
            },
          ),
          const Divider(height: 32),

          // Preferences Section
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              'Preferences',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ),
          SwitchListTile(
            title: const Text('Push Notifications'),
            subtitle: const Text('Receive alerts when a timer ends'),
            value: _notificationsEnabled,
            activeThumbColor: Theme.of(context).colorScheme.primary,
            onChanged: (bool value) {
              setState(() => _notificationsEnabled = value);
            },
          ),
          SwitchListTile(
            title: const Text('Strict Focus Mode'),
            subtitle: const Text('Prevents canceling focus sessions early'),
            value: _strictFocusEnabled,
            activeThumbColor: Theme.of(context).colorScheme.primary,
            onChanged: (bool value) {
              setState(() => _strictFocusEnabled = value);
            },
          ),
          SwitchListTile(
            title: const Text('Daily Reminders'),
            subtitle: const Text('Remind me to start my first focus session'),
            value: _dailyReminders,
            activeThumbColor: Theme.of(context).colorScheme.primary,
            onChanged: (bool value) {
              setState(() => _dailyReminders = value);
            },
          ),
          const Divider(height: 32),

        ],
      ),
    );
  }
}
