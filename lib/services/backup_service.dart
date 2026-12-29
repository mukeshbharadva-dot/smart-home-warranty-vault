import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'database_service.dart';
import 'file_storage_service.dart';

class BackupExportResult {
  const BackupExportResult({
    required this.file,
    required this.encrypted,
    required this.attachmentCount,
  });

  final File file;
  final bool encrypted;
  final int attachmentCount;
}

class BackupRestoreResult {
  const BackupRestoreResult({
    required this.restoredAttachments,
    required this.exportedAt,
  });

  final int restoredAttachments;
  final String exportedAt;
}

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Full-vault offline backup & restore service bundling the SQLite database
/// plus all `vault_files/` documents into a standard `.zip` archive or an
/// authenticated AES-256-CBC + HMAC-SHA256 `.vault` encrypted archive.
class BackupService {
  BackupService({
    required DatabaseService databaseService,
    required FileStorageService fileStorageService,
  }) : _dbService = databaseService,
       _fileStorage = fileStorageService;

  static const String _magicHeader = 'SHWV1ENC';
  static const int _saltLen = 16;
  static const int _ivLen = 16;
  static const int _macLen = 32;
  static const int _kdfIterations = 10000;

  final DatabaseService _dbService;
  final FileStorageService _fileStorage;

  /// Returns true if the given file begins with the encrypted vault header.
  Future<bool> isEncryptedBackupFile(File file) async {
    final raf = await file.open();
    try {
      final header = await raf.read(_magicHeader.length);
      return utf8.decode(header, allowMalformed: true) == _magicHeader;
    } finally {
      await raf.close();
    }
  }

  /// Exports the SQLite database and every attachment file into a `.zip`
  /// archive (or AES-256 encrypted `.vault` archive if [passphrase] is set).
  Future<BackupExportResult> exportVault({
    String? passphrase,
    Directory? outputDirectoryOverride,
  }) async {
    // Ensure database exists and flush writes cleanly
    await _dbService.database;
    final dbPath = await _dbService.getDatabasePath();
    final dbFile = File(dbPath);
    if (!await dbFile.exists()) {
      throw const BackupException('Vault database file was not found.');
    }

    final archive = Archive();

    // 1) Add SQLite database file
    final dbBytes = await dbFile.readAsBytes();
    archive.addFile(
      ArchiveFile(DatabaseService.dbFileName, dbBytes.length, dbBytes),
    );

    // 2) Add all local vault attachments preserving relative structure
    final vaultDir = await _fileStorage.getVaultDirectory();
    int attachmentCount = 0;
    if (await vaultDir.exists()) {
      await for (final entity in vaultDir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is File) {
          final rel = p.relative(entity.path, from: vaultDir.path);
          final posixRel = rel.replaceAll('\\', '/');
          final bytes = await entity.readAsBytes();
          archive.addFile(
            ArchiveFile(
              '${FileStorageService.vaultFolderName}/$posixRel',
              bytes.length,
              bytes,
            ),
          );
          attachmentCount++;
        }
      }
    }

    // 3) Add manifest metadata
    final manifestJson = jsonEncode({
      'app': 'Smart Home & Warranty Vault Pro',
      'format_version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'db_file': DatabaseService.dbFileName,
      'attachment_count': attachmentCount,
    });
    final manifestBytes = utf8.encode(manifestJson);
    archive.addFile(
      ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
    );

    final encodedZip = ZipEncoder().encode(archive);
    if (encodedZip == null) {
      throw const BackupException('Failed to encode ZIP backup archive.');
    }
    final zipBytes = Uint8List.fromList(encodedZip);

    final useEncryption = passphrase != null && passphrase.trim().isNotEmpty;
    final finalBytes = useEncryption
        ? _encryptBytes(zipBytes, passphrase.trim())
        : zipBytes;

    final outDir = outputDirectoryOverride ?? await getTemporaryDirectory();
    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final ext = useEncryption ? 'vault' : 'zip';
    final outFile = File(
      p.join(outDir.path, 'WarrantyVaultBackup_$timestamp.$ext'),
    );
    await outFile.writeAsBytes(finalBytes, flush: true);

    return BackupExportResult(
      file: outFile,
      encrypted: useEncryption,
      attachmentCount: attachmentCount,
    );
  }

  /// Restores the vault from a standard `.zip` or encrypted `.vault` backup.
  /// Performs manifest & SQLite validation and rolls back on failure.
  Future<BackupRestoreResult> restoreVault({
    required File backupFile,
    String? passphrase,
  }) async {
    if (!await backupFile.exists()) {
      throw const BackupException('Selected backup file does not exist.');
    }

    final rawBytes = await backupFile.readAsBytes();
    Uint8List zipBytes;

    if (_hasEncryptedHeader(rawBytes)) {
      if (passphrase == null || passphrase.trim().isEmpty) {
        throw const BackupException(
          'This backup is encrypted. Please enter its passphrase to restore.',
        );
      }
      zipBytes = _decryptBytes(rawBytes, passphrase.trim());
    } else {
      zipBytes = rawBytes;
    }

    Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (_) {
      throw const BackupException(
        'Invalid backup archive. Please pick a valid Warranty Vault ZIP or .vault file.',
      );
    }

    ArchiveFile? dbEntry;
    ArchiveFile? manifestEntry;
    final fileEntries = <ArchiveFile>[];

    for (final entry in archive) {
      if (!entry.isFile) continue;
      final name = entry.name.replaceAll('\\', '/');
      if (name == DatabaseService.dbFileName) {
        dbEntry = entry;
      } else if (name == 'manifest.json') {
        manifestEntry = entry;
      } else if (name.startsWith('${FileStorageService.vaultFolderName}/')) {
        // Guard against zip-slip path traversal
        if (!name.contains('..')) {
          fileEntries.add(entry);
        }
      }
    }

    if (dbEntry == null) {
      throw const BackupException(
        'Backup is missing warranty_vault.db and cannot be restored.',
      );
    }

    final dbBytes = Uint8List.fromList(dbEntry.content as List<int>);
    if (dbBytes.length < 16 ||
        utf8.decode(dbBytes.sublist(0, 15), allowMalformed: true) !=
            'SQLite format 3') {
      throw const BackupException(
        'Database inside backup archive is corrupted or not a valid SQLite file.',
      );
    }

    String exportedAt = 'Unknown date';
    if (manifestEntry != null) {
      try {
        final decoded = jsonDecode(
          utf8.decode(manifestEntry.content as List<int>),
        ) as Map<String, dynamic>;
        exportedAt = decoded['exported_at']?.toString() ?? exportedAt;
      } catch (_) {}
    }

    // Close active SQLite handle before swapping files
    await _dbService.close();

    final dbPath = await _dbService.getDatabasePath();
    final dbFile = File(dbPath);
    final backupOldDb = File('$dbPath.rollback');
    final vaultDir = await _fileStorage.getVaultDirectory();
    final rollbackVaultDir = Directory('${vaultDir.path}_rollback');

    try {
      if (await dbFile.exists()) {
        await dbFile.copy(backupOldDb.path);
      }
      if (await rollbackVaultDir.exists()) {
        await rollbackVaultDir.delete(recursive: true);
      }
      if (await vaultDir.exists()) {
        await vaultDir.rename(rollbackVaultDir.path);
      }

      // Write restored DB & clean any lingering WAL/SHM journals
      await dbFile.writeAsBytes(dbBytes, flush: true);
      for (final suffix in ['-wal', '-shm']) {
        final journal = File('$dbPath$suffix');
        if (await journal.exists()) await journal.delete();
      }

      // Recreate vault_files directory and extract attachments
      await vaultDir.create(recursive: true);
      int restoredCount = 0;
      for (final entry in fileEntries) {
        final rel = entry.name
            .replaceAll('\\', '/')
            .substring('${FileStorageService.vaultFolderName}/'.length);
        final segments = rel.split('/').where((s) => s.isNotEmpty).toList();
        if (segments.isEmpty) continue;
        final destFile = File(p.joinAll([vaultDir.path, ...segments]));
        await destFile.parent.create(recursive: true);
        await destFile.writeAsBytes(entry.content as List<int>, flush: true);
        restoredCount++;
      }

      // Verify restored DB opens cleanly
      await _dbService.fetchAllBundles();

      // Cleanup rollback copies
      if (await backupOldDb.exists()) await backupOldDb.delete();
      if (await rollbackVaultDir.exists()) {
        await rollbackVaultDir.delete(recursive: true);
      }

      return BackupRestoreResult(
        restoredAttachments: restoredCount,
        exportedAt: exportedAt,
      );
    } catch (e) {
      // Roll back to prior vault state on any error
      await _dbService.close();
      if (await backupOldDb.exists()) {
        await backupOldDb.copy(dbPath);
        await backupOldDb.delete();
      }
      if (await rollbackVaultDir.exists()) {
        if (await vaultDir.exists()) {
          await vaultDir.delete(recursive: true);
        }
        await rollbackVaultDir.rename(vaultDir.path);
      }
      if (e is BackupException) rethrow;
      throw BackupException('Restore failed and previous vault was kept: $e');
    }
  }

  static bool _hasEncryptedHeader(Uint8List bytes) {
    if (bytes.length < _magicHeader.length + _saltLen + _ivLen + _macLen + 16) {
      return false;
    }
    return utf8.decode(
          bytes.sublist(0, _magicHeader.length),
          allowMalformed: true,
        ) ==
        _magicHeader;
  }

  static Uint8List _encryptBytes(Uint8List plainBytes, String passphrase) {
    final rng = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(_saltLen, (_) => rng.nextInt(256)),
    );
    final ivBytes = Uint8List.fromList(
      List<int>.generate(_ivLen, (_) => rng.nextInt(256)),
    );

    final keys = _deriveKeys(passphrase, salt);
    final aesKey = enc.Key(keys.encKey);
    final iv = enc.IV(ivBytes);
    final encrypter = enc.Encrypter(enc.AES(aesKey, mode: enc.AESMode.cbc));
    final encrypted = encrypter.encryptBytes(plainBytes, iv: iv);

    final payloadWithoutMac = BytesBuilder()
      ..add(utf8.encode(_magicHeader))
      ..add(salt)
      ..add(ivBytes)
      ..add(encrypted.bytes);
    final body = payloadWithoutMac.takeBytes();

    final mac = Hmac(sha256, keys.macKey).convert(body).bytes;
    final full = BytesBuilder()
      ..add(body)
      ..add(mac);
    return full.takeBytes();
  }

  static Uint8List _decryptBytes(Uint8List data, String passphrase) {
    final headerLen = _magicHeader.length;
    final bodyLen = data.length - _macLen;
    final body = data.sublist(0, bodyLen);
    final storedMac = data.sublist(bodyLen);

    final salt = data.sublist(headerLen, headerLen + _saltLen);
    final ivBytes = data.sublist(
      headerLen + _saltLen,
      headerLen + _saltLen + _ivLen,
    );
    final cipherBytes = data.sublist(headerLen + _saltLen + _ivLen, bodyLen);

    final keys = _deriveKeys(passphrase, salt);
    final computedMac = Hmac(sha256, keys.macKey).convert(body).bytes;

    if (!_constantTimeEquals(storedMac, computedMac)) {
      throw const BackupException(
        'Incorrect passphrase or corrupted encrypted vault backup.',
      );
    }

    final aesKey = enc.Key(keys.encKey);
    final iv = enc.IV(ivBytes);
    final encrypter = enc.Encrypter(enc.AES(aesKey, mode: enc.AESMode.cbc));
    try {
      return Uint8List.fromList(
        encrypter.decryptBytes(enc.Encrypted(cipherBytes), iv: iv),
      );
    } catch (_) {
      throw const BackupException(
        'Unable to decrypt backup with this passphrase.',
      );
    }
  }

  /// Derives independent 32-byte encryption and 32-byte MAC keys via PBKDF2-HMAC-SHA256.
  static ({Uint8List encKey, Uint8List macKey}) _deriveKeys(
    String passphrase,
    Uint8List salt,
  ) {
    final passBytes = utf8.encode(passphrase);
    final block1 = _pbkdf2Block(passBytes, salt, 1);
    final block2 = _pbkdf2Block(passBytes, salt, 2);
    return (encKey: block1, macKey: block2);
  }

  static Uint8List _pbkdf2Block(
    List<int> password,
    Uint8List salt,
    int blockIndex,
  ) {
    final hmac = Hmac(sha256, password);
    final initial = Uint8List(salt.length + 4)
      ..setRange(0, salt.length, salt)
      ..[salt.length] = (blockIndex >> 24) & 0xFF
      ..[salt.length + 1] = (blockIndex >> 16) & 0xFF
      ..[salt.length + 2] = (blockIndex >> 8) & 0xFF
      ..[salt.length + 3] = blockIndex & 0xFF;

    var u = Uint8List.fromList(hmac.convert(initial).bytes);
    final out = Uint8List.fromList(u);
    for (int i = 1; i < _kdfIterations; i++) {
      u = Uint8List.fromList(hmac.convert(u).bytes);
      for (int j = 0; j < out.length; j++) {
        out[j] ^= u[j];
      }
    }
    return out;
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
