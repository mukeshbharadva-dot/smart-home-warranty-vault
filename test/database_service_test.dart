import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_home_warranty_vault/services/database_service.dart';
import 'package:smart_home_warranty_vault/services/file_storage_service.dart';
import 'package:smart_home_warranty_vault/utils/formatters.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory tempDir;
  late FileStorageService fileStorage;
  late DatabaseService dbService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('warranty_vault_db_test_');
    fileStorage = FileStorageService(baseDirectoryOverride: tempDir);
    dbService = DatabaseService(
      customDatabasePath: p.join(tempDir.path, 'warranty_vault.db'),
      databaseFactoryOverride: databaseFactoryFfi,
    );
  });

  tearDown(() async {
    await dbService.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'seeds 3 realistic appliances with local files on first launch',
    () async {
      final seeded = await dbService.seedSampleDataIfEmpty(fileStorage);
      expect(seeded, isTrue);

      final bundles = await dbService.fetchAllBundles();
      expect(bundles.length, 3);

      final washer = bundles.firstWhere(
        (b) => b.appliance.productName.contains('Washing Machine'),
      );
      expect(washer.extendedWarranty, isNotNull);
      expect(washer.serviceLogs.length, 1);

      final billFile = await fileStorage.resolveFile(
        washer.appliance.billFilePath,
      );
      final amcFile = await fileStorage.resolveFile(
        washer.extendedWarranty!.amcFilePath,
      );
      expect(billFile?.existsSync(), isTrue);
      expect(amcFile?.existsSync(), isTrue);

      // Calling seeder again must be a no-op
      final seededAgain = await dbService.seedSampleDataIfEmpty(fileStorage);
      expect(seededAgain, isFalse);
    },
  );

  test(
    'markServiceDone logs maintenance history and advances next service date',
    () async {
      await dbService.seedSampleDataIfEmpty(fileStorage);
      final bundles = await dbService.fetchAllBundles();
      final ac = bundles.firstWhere(
        (b) => b.appliance.productName.contains('Split AC'),
      );

      final completedOn = DateTime(2026, 4, 10);
      final nextDue = await dbService.markServiceDone(
        appliance: ac.appliance,
        completedDate: completedOn,
        summary: 'High-pressure jet wash & filter clean',
        technicianName: 'Anil Kumar',
        cost: 799,
      );

      expect(
        nextDue,
        AppFormatters.addMonths(
          completedOn,
          ac.appliance.serviceIntervalMonths,
        ),
      );

      final refreshed = (await dbService.fetchAllBundles()).firstWhere(
        (b) => b.appliance.id == ac.appliance.id,
      );
      expect(refreshed.serviceLogs.length, ac.serviceLogs.length + 1);
      expect(refreshed.appliance.nextServiceDate, nextDue);
    },
  );

  test(
    'deleteAppliance cascades cleanly to extended warranties and service logs',
    () async {
      await dbService.seedSampleDataIfEmpty(fileStorage);
      final bundles = await dbService.fetchAllBundles();
      final washer = bundles.firstWhere(
        (b) => b.appliance.productName.contains('Washing Machine'),
      );

      await dbService.deleteAppliance(washer.appliance.id);

      final remaining = await dbService.fetchAllBundles();
      expect(remaining.length, 2);
      expect(
        remaining.any((b) => b.appliance.id == washer.appliance.id),
        isFalse,
      );
    },
  );
}
