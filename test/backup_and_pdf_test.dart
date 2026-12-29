import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:smart_home_warranty_vault/models/app_settings.dart';
import 'package:smart_home_warranty_vault/services/backup_service.dart';
import 'package:smart_home_warranty_vault/services/claim_kit_pdf_service.dart';
import 'package:smart_home_warranty_vault/services/database_service.dart';
import 'package:smart_home_warranty_vault/services/file_storage_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late Directory tempDir;
  late FileStorageService fileStorage;
  late DatabaseService dbService;
  late BackupService backupService;
  late ClaimKitPdfService pdfService;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('warranty_vault_pkg_test_');
    fileStorage = FileStorageService(baseDirectoryOverride: tempDir);
    dbService = DatabaseService(
      customDatabasePath: p.join(tempDir.path, 'warranty_vault.db'),
      databaseFactoryOverride: databaseFactoryFfi,
    );
    backupService = BackupService(
      databaseService: dbService,
      fileStorageService: fileStorage,
    );
    pdfService = ClaimKitPdfService(fileStorage: fileStorage);
    await dbService.seedSampleDataIfEmpty(fileStorage);
  });

  tearDown(() async {
    await dbService.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('ClaimKitPdfService generates valid multi-page PDF bytes', () async {
    final bundles = await dbService.fetchAllBundles();
    final washer = bundles.firstWhere(
      (b) => b.appliance.productName.contains('Washing Machine'),
    );

    final bytes = await pdfService.generateClaimKitBytes(
      bundle: washer,
      settings: const AppSettings(),
      rasterizeAttachedPdfs: false,
    );

    expect(bytes.length, greaterThan(1000));
    expect(utf8.decode(bytes.sublist(0, 5)), '%PDF-');
  });

  test(
    'BackupService exports and restores standard ZIP archive with files',
    () async {
      final exportRes = await backupService.exportVault(
        outputDirectoryOverride: tempDir,
      );
      expect(exportRes.encrypted, isFalse);
      expect(exportRes.file.existsSync(), isTrue);
      expect(exportRes.attachmentCount, greaterThanOrEqualTo(3));

      // Delete an item from live DB, then restore from ZIP
      final beforeDelete = await dbService.fetchAllBundles();
      await dbService.deleteAppliance(beforeDelete.first.appliance.id);
      expect((await dbService.fetchAllBundles()).length, 2);

      final restoreRes = await backupService.restoreVault(
        backupFile: exportRes.file,
      );
      expect(restoreRes.restoredAttachments, exportRes.attachmentCount);
      expect((await dbService.fetchAllBundles()).length, 3);
    },
  );

  test(
    'BackupService supports AES-256 encrypted export & rejects wrong password',
    () async {
      final exportRes = await backupService.exportVault(
        passphrase: 'VaultSecret#2026',
        outputDirectoryOverride: tempDir,
      );
      expect(exportRes.encrypted, isTrue);
      expect(await backupService.isEncryptedBackupFile(exportRes.file), isTrue);

      // Wrong passphrase must throw BackupException
      expect(
        () => backupService.restoreVault(
          backupFile: exportRes.file,
          passphrase: 'WrongPassword',
        ),
        throwsA(isA<BackupException>()),
      );

      // Correct passphrase succeeds
      final restoreRes = await backupService.restoreVault(
        backupFile: exportRes.file,
        passphrase: 'VaultSecret#2026',
      );
      expect(restoreRes.restoredAttachments, exportRes.attachmentCount);
      expect((await dbService.fetchAllBundles()).length, 3);
    },
  );
}
