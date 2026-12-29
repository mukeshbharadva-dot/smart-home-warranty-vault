import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/vault_provider.dart';
import 'screens/app_lock_screen.dart';
import 'screens/main_shell_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final provider = VaultProvider();
  await provider.initialize();
  runApp(SmartHomeWarrantyVaultApp(provider: provider));
}

class SmartHomeWarrantyVaultApp extends StatelessWidget {
  const SmartHomeWarrantyVaultApp({super.key, required this.provider});

  final VaultProvider provider;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<VaultProvider>.value(
      value: provider,
      child: Consumer<VaultProvider>(
        builder: (context, vault, _) {
          return MaterialApp(
            title: 'Smart Home & Warranty Vault Pro',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme(),
            darkTheme: AppTheme.darkTheme(),
            themeMode: vault.settings.themeMode,
            home: vault.settings.biometricLockEnabled && !vault.isUnlocked
                ? const AppLockScreen()
                : const MainShellScreen(),
          );
        },
      ),
    );
  }
}
