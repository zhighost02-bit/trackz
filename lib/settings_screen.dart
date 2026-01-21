import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'theme_provider.dart';
import 'package:study_tracker/sound/sfx.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        centerTitle: true,
      ),
      body: ListView(
        children: [
          // Theme Settings
          ListTile(
            leading: const Icon(Icons.palette_outlined),
            title: const Text('Theme'),
            subtitle: const Text('Choose your preferred theme'),
            trailing: Consumer<ThemeProvider>(
              builder: (context, themeProvider, child) {
                return Switch(
                  value: themeProvider.isDarkMode,
                  onChanged: (value) {
                    SoundManager().playButtonClick();
                    themeProvider.toggleTheme();
                  },
                  activeColor: Theme.of(context).colorScheme.primary,
                );
              },
            ),
          ),

          // Theme Mode Display
          Consumer<ThemeProvider>(
            builder: (context, themeProvider, child) {
              return ListTile(
                leading: Icon(
                  themeProvider.isDarkMode
                      ? Icons.dark_mode
                      : Icons.light_mode,
                ),
                title: Text(
                  themeProvider.isDarkMode ? 'Dark Mode' : 'Light Mode',
                ),
                subtitle: Text(
                  themeProvider.isDarkMode
                      ? 'Using dark theme'
                      : 'Using light theme',
                ),
              );
            },
          ),

          const Divider(),

          // Other settings can be added here in the future
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('About'),
            subtitle: Text('Version 1.0.0'),
            enabled: false,
          ),
        ],
      ),
    );
  }
}