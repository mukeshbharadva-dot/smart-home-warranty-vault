import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/vault_provider.dart';
import 'add_edit_appliance_screen.dart';
import 'insights_settings_screen.dart';
import 'reminders_screen.dart';
import 'vault_home_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedIndex = 0;

  static const List<Widget> _tabs = [
    VaultHomeScreen(),
    RemindersScreen(),
    InsightsSettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final badgeCount = context.select<VaultProvider, int>(
      (v) => v.urgentReminderBadgeCount,
    );

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _tabs),
      floatingActionButton: _selectedIndex == 0
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AddEditApplianceScreen(),
                ),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Appliance'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.shield_outlined),
            selectedIcon: Icon(Icons.shield_rounded),
            label: 'Vault',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: badgeCount > 0,
              label: Text('$badgeCount'),
              child: const Icon(Icons.calendar_month_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: badgeCount > 0,
              label: Text('$badgeCount'),
              child: const Icon(Icons.calendar_month_rounded),
            ),
            label: 'Reminders',
          ),
          const NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights_rounded),
            label: 'Insights',
          ),
        ],
      ),
    );
  }
}
