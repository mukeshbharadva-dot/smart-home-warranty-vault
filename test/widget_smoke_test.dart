import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_home_warranty_vault/main.dart';
import 'package:smart_home_warranty_vault/providers/vault_provider.dart';
import 'package:smart_home_warranty_vault/services/database_service.dart';
import 'package:smart_home_warranty_vault/services/file_storage_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('boots Vault app, renders 3 seeded appliances, switches tabs', (
    WidgetTester tester,
  ) async {
    final tempDir = await Directory.systemTemp.createTemp(
      'warranty_vault_widget_test_',
    );
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    final fileStorage = FileStorageService(baseDirectoryOverride: tempDir);
    final dbService = DatabaseService(
      customDatabasePath: p.join(tempDir.path, 'warranty_vault.db'),
      databaseFactoryOverride: databaseFactoryFfi,
    );
    final provider = VaultProvider(
      databaseService: dbService,
      fileStorageService: fileStorage,
      enableNotifications: false,
    );
    await provider.initialize();

    await tester.pumpWidget(SmartHomeWarrantyVaultApp(provider: provider));
    await tester.pumpAndSettle();

    // Tab 1: Dashboard shows 3 seeded appliances
    expect(find.text('Warranty Vault Pro'), findsOneWidget);
    expect(find.textContaining('LG 8kg'), findsOneWidget);
    expect(find.textContaining('Samsung Galaxy S24 Ultra'), findsOneWidget);
    expect(find.textContaining('Daikin 1.5 Ton'), findsOneWidget);

    // Switch to Tab 2: Reminders & Calendar
    await tester.tap(find.text('Reminders'));
    await tester.pumpAndSettle();
    expect(find.text('Reminders & Calendar'), findsOneWidget);

    // Switch to Tab 3: Insights & Settings
    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();
    expect(find.text('Insights & Settings'), findsOneWidget);
    expect(find.text('Category Spending Breakdown'), findsOneWidget);

    await dbService.close();
  });
}
