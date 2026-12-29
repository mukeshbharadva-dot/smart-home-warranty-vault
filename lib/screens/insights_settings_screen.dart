import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/app_settings.dart';
import '../providers/vault_provider.dart';
import '../services/notification_service.dart';
import '../services/permission_service.dart';
import '../utils/formatters.dart';
import '../widgets/spending_chart_card.dart';

class InsightsSettingsScreen extends StatefulWidget {
  const InsightsSettingsScreen({super.key});

  @override
  State<InsightsSettingsScreen> createState() => _InsightsSettingsScreenState();
}

class _InsightsSettingsScreenState extends State<InsightsSettingsScreen> {
  bool _backupBusy = false;

  Future<void> _exportBackup() async {
    final passphrase = await _showExportOptionsDialog();
    if (passphrase == null || !mounted) return; // cancelled

    setState(() => _backupBusy = true);
    try {
      final vault = context.read<VaultProvider>();
      final result = await vault.exportVaultBackup(
        passphrase: passphrase.isEmpty ? null : passphrase,
      );
      await Share.shareXFiles(
        [XFile(result.file.path)],
        subject: 'Smart Home & Warranty Vault Pro Backup',
        text: result.encrypted
            ? 'Encrypted Vault Backup (${result.attachmentCount} bill/AMC files). Keep your passphrase safe.'
            : 'Standard ZIP Vault Backup (${result.attachmentCount} bill/AMC files).',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Exported ${result.encrypted ? 'encrypted .vault' : 'standard .zip'} archive (${result.attachmentCount} files).',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Backup export failed: $e')));
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  /// Returns `null` if user cancelled, empty string `""` for standard ZIP,
  /// or non-empty passphrase for AES-256 encrypted `.vault` export.
  Future<String?> _showExportOptionsDialog() async {
    bool useEncryption = false;
    final passCtrl = TextEditingController();
    final result = await showDialog<String?>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Export Full Vault Backup'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Packages your SQLite database and every offline bill, warranty card, and AMC PDF for easy phone migration.',
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Encrypt with Passphrase'),
                subtitle: const Text('AES-256 + HMAC (.vault)'),
                value: useEncryption,
                onChanged: (v) => setDialogState(() => useEncryption = v),
              ),
              if (useEncryption) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Backup Passphrase',
                    hintText: 'Minimum 4 characters',
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (useEncryption && passCtrl.text.trim().length < 4) {
                  return;
                }
                Navigator.of(ctx)
                    .pop(useEncryption ? passCtrl.text.trim() : '');
              },
              child: Text(useEncryption ? 'Export Encrypted' : 'Export ZIP'),
            ),
          ],
        ),
      ),
    );
    passCtrl.dispose();
    return result;
  }

  Future<void> _importBackup() async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip', 'vault'],
    );
    final path = picked?.files.single.path;
    if (path == null || !mounted) return;

    final file = File(path);
    final vault = context.read<VaultProvider>();
    final isEncrypted = await vault.backupService.isEncryptedBackupFile(file);
    if (!mounted) return;

    String? passphrase;
    if (isEncrypted) {
      passphrase = await _promptPassphraseDialog();
      if (passphrase == null || !mounted) return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Vault Backup?'),
        content: const Text(
          'This replaces your current local vault database and attachments with the backup contents. If restoration fails, your current vault is automatically kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Restore Now'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _backupBusy = true);
    try {
      final result = await vault.restoreVaultBackup(
        backupFile: file,
        passphrase: passphrase,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Vault restored (${result.restoredAttachments} files imported).',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Restore failed: $e')));
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  Future<String?> _promptPassphraseDialog() async {
    final passCtrl = TextEditingController();
    final pass = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter Backup Passphrase'),
        content: TextField(
          controller: passCtrl,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Passphrase',
            hintText: 'Enter passphrase used during export',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(passCtrl.text.trim()),
            child: const Text('Decrypt & Continue'),
          ),
        ],
      ),
    );
    passCtrl.dispose();
    return pass;
  }

  Future<void> _toggleBiometricLock(bool enable) async {
    final vault = context.read<VaultProvider>();
    if (enable) {
      final result = await vault.authService.authenticate(
        reason: 'Verify Fingerprint, Face ID, or PIN to enable App Lock',
      );
      if (!mounted) return;
      if (!result.authenticated) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message ??
                  'Could not enable App Lock without verification.',
            ),
          ),
        );
        return;
      }
    }
    await vault.updateSettings(
      vault.settings.copyWith(biometricLockEnabled: enable),
    );
  }

  Future<void> _sendTestNotification() async {
    final granted = await PermissionService.ensureNotificationPermission(
      context,
    );
    if (!granted || !mounted) return;
    await NotificationService.instance.requestPermissions();
    await NotificationService.instance.showTestNotification();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Test alert sent!')));
  }

  @override
  Widget build(BuildContext context) {
    final vault = context.watch<VaultProvider>();
    final settings = vault.settings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Insights & Settings'),
            Text(
              'Analytics, Full Backup & Security',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
        children: [
          // Category Spending Chart
          SpendingChartCard(
            spendingByCategory: vault.spendingByCategory,
            countByCategory: vault.countByCategory,
            settings: settings,
          ),
          const SizedBox(height: 12),

          // AMC & Maintenance Spend Summary
          Row(
            children: [
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AMC Investment',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          AppFormatters.formatCurrency(
                            vault.totalAmcInvestment,
                            currencyCode: settings.currencyCode,
                            currencySymbol: settings.currencySymbol,
                          ),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Repairs & Service',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          AppFormatters.formatCurrency(
                            vault.totalServiceSpend,
                            currencyCode: settings.currencyCode,
                            currencySymbol: settings.currencySymbol,
                          ),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Full Vault Backup & Phone Migration Card
          Text(
            'Full Vault Backup & Migration',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.archive_outlined, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Offline ZIP / Encrypted Archive',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Bundles your SQLite database and all stored bills, warranty cards, and AMC PDFs into one portable file.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_backupBusy)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: CircularProgressIndicator(),
                      ),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _exportBackup,
                            icon: const Icon(
                              Icons.file_upload_outlined,
                              size: 18,
                            ),
                            label: const Text('Export Vault'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _importBackup,
                            icon: const Icon(
                              Icons.file_download_outlined,
                              size: 18,
                            ),
                            label: const Text('Import Vault'),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Security & Preferences
          Text(
            'Security & Preferences',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(
                    Icons.fingerprint_rounded,
                    color: scheme.primary,
                  ),
                  title: const Text(
                    'Biometric / Device PIN Lock',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Require Fingerprint, Face ID, or PIN on app launch',
                  ),
                  value: settings.biometricLockEnabled,
                  onChanged: _toggleBiometricLock,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.notifications_active_outlined,
                    color: scheme.primary,
                  ),
                  title: const Text(
                    'Default Alert Lead-Time',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Primary alert ${settings.alertLeadDays} days before expiry (+ 7-day urgent alert)',
                  ),
                  trailing: DropdownButton<int>(
                    value: settings.alertLeadDays,
                    underline: const SizedBox.shrink(),
                    items: const [7, 15, 30, 60]
                        .map(
                          (days) => DropdownMenuItem(
                            value: days,
                            child: Text('$days days'),
                          ),
                        )
                        .toList(),
                    onChanged: (days) {
                      if (days != null) {
                        vault.updateSettings(
                          settings.copyWith(alertLeadDays: days),
                        );
                      }
                    },
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.currency_rupee_rounded,
                    color: scheme.primary,
                  ),
                  title: const Text(
                    'Currency',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    SupportedCurrency.byCode(settings.currencyCode).label,
                  ),
                  trailing: DropdownButton<String>(
                    value: settings.currencyCode,
                    underline: const SizedBox.shrink(),
                    items: SupportedCurrency.all
                        .map(
                          (c) => DropdownMenuItem(
                            value: c.code,
                            child: Text('${c.symbol.trim()} ${c.code}'),
                          ),
                        )
                        .toList(),
                    onChanged: (code) {
                      if (code != null) {
                        final cur = SupportedCurrency.byCode(code);
                        vault.updateSettings(
                          settings.copyWith(
                            currencyCode: cur.code,
                            currencySymbol: cur.symbol,
                          ),
                        );
                      }
                    },
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Appearance Theme',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('System'),
                              ),
                              icon: Icon(
                                Icons.brightness_auto_rounded,
                                size: 16,
                              ),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Light'),
                              ),
                              icon: Icon(Icons.light_mode_outlined, size: 16),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text('Dark'),
                              ),
                              icon: Icon(Icons.dark_mode_outlined, size: 16),
                            ),
                          ],
                          selected: {settings.themeMode},
                          onSelectionChanged: (selection) {
                            vault.updateSettings(
                              settings.copyWith(themeMode: selection.first),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    Icons.notifications_none_rounded,
                    color: scheme.primary,
                  ),
                  title: const Text(
                    'Test Local Notification',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Verify offline expiry & maintenance alerts work on this phone',
                  ),
                  trailing: TextButton(
                    onPressed: _sendTestNotification,
                    child: const Text('Send Test'),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),
          Center(
            child: Text(
              'Smart Home & Warranty Vault Pro · v1.0.0 · 100% Offline',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
