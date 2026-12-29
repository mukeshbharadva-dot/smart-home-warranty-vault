import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../models/app_settings.dart';
import '../models/appliance.dart';
import '../models/appliance_bundle.dart';
import '../models/extended_warranty.dart';
import '../models/service_log.dart';
import '../utils/formatters.dart';
import 'file_storage_service.dart';

class DatabaseService {
  DatabaseService({
    String? customDatabasePath,
    DatabaseFactory? databaseFactoryOverride,
  }) : _customDatabasePath = customDatabasePath,
       _databaseFactoryOverride = databaseFactoryOverride;

  static const String dbFileName = 'warranty_vault.db';
  static const int dbVersion = 1;

  final String? _customDatabasePath;
  final DatabaseFactory? _databaseFactoryOverride;
  final Uuid _uuid = const Uuid();

  Database? _db;

  Future<String> getDatabasePath() async {
    if (_customDatabasePath != null) return _customDatabasePath;
    final databasesPath = await getDatabasesPath();
    return p.join(databasesPath, dbFileName);
  }

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final path = await getDatabasePath();
    final parent = Directory(p.dirname(path));
    if (!await parent.exists()) {
      await parent.create(recursive: true);
    }

    final factory = _databaseFactoryOverride ?? databaseFactory;
    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: dbVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _createSchema(db);
        },
      ),
    );
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE appliances (
        id TEXT PRIMARY KEY,
        product_name TEXT NOT NULL,
        brand TEXT NOT NULL,
        model TEXT NOT NULL,
        serial_or_imei TEXT NOT NULL,
        room_or_owner TEXT NOT NULL,
        category TEXT NOT NULL,
        purchase_date TEXT NOT NULL,
        price REAL NOT NULL DEFAULT 0,
        store_name TEXT NOT NULL DEFAULT '',
        warranty_months INTEGER NOT NULL DEFAULT 12,
        customer_care_phone TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        bill_file_path TEXT,
        warranty_card_path TEXT,
        service_reminder_enabled INTEGER NOT NULL DEFAULT 0,
        service_interval_months INTEGER NOT NULL DEFAULT 6,
        next_service_date TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE extended_warranties (
        id TEXT PRIMARY KEY,
        appliance_id TEXT NOT NULL UNIQUE,
        plan_provider TEXT NOT NULL,
        expiry_date TEXT NOT NULL,
        plan_cost REAL NOT NULL DEFAULT 0,
        amc_file_path TEXT,
        notes TEXT NOT NULL DEFAULT '',
        FOREIGN KEY (appliance_id) REFERENCES appliances(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE service_logs (
        id TEXT PRIMARY KEY,
        appliance_id TEXT NOT NULL,
        service_date TEXT NOT NULL,
        issue_summary TEXT NOT NULL,
        technician_name TEXT NOT NULL DEFAULT '',
        technician_phone TEXT NOT NULL DEFAULT '',
        cost REAL NOT NULL DEFAULT 0,
        log_type TEXT NOT NULL DEFAULT 'repair',
        notes TEXT NOT NULL DEFAULT '',
        FOREIGN KEY (appliance_id) REFERENCES appliances(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_service_logs_appliance ON service_logs(appliance_id)',
    );
    await db.execute(
      'CREATE INDEX idx_appliances_category ON appliances(category)',
    );
  }

  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
    }
    _db = null;
  }

  /// Fetches all appliances joined with their extended warranty & service logs.
  Future<List<ApplianceBundle>> fetchAllBundles() async {
    final db = await database;
    final applianceRows = await db.query(
      'appliances',
      orderBy: 'updated_at DESC',
    );
    final amcRows = await db.query('extended_warranties');
    final logRows = await db.query(
      'service_logs',
      orderBy: 'service_date DESC',
    );

    final amcByAppliance = <String, ExtendedWarranty>{};
    for (final row in amcRows) {
      final amc = ExtendedWarranty.fromMap(row);
      amcByAppliance[amc.applianceId] = amc;
    }

    final logsByAppliance = <String, List<ServiceLog>>{};
    for (final row in logRows) {
      final log = ServiceLog.fromMap(row);
      logsByAppliance.putIfAbsent(log.applianceId, () => []).add(log);
    }

    return applianceRows.map((row) {
      final appliance = Appliance.fromMap(row);
      return ApplianceBundle(
        appliance: appliance,
        extendedWarranty: amcByAppliance[appliance.id],
        serviceLogs: logsByAppliance[appliance.id] ?? const [],
      );
    }).toList();
  }

  Future<void> upsertAppliance({
    required Appliance appliance,
    ExtendedWarranty? extendedWarranty,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert(
        'appliances',
        appliance.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      if (extendedWarranty != null) {
        await txn.insert(
          'extended_warranties',
          extendedWarranty.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } else {
        await txn.delete(
          'extended_warranties',
          where: 'appliance_id = ?',
          whereArgs: [appliance.id],
        );
      }
    });
  }

  Future<void> deleteAppliance(String applianceId) async {
    final db = await database;
    await db.delete('appliances', where: 'id = ?', whereArgs: [applianceId]);
  }

  Future<void> insertServiceLog(ServiceLog log) async {
    final db = await database;
    await db.insert(
      'service_logs',
      log.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteServiceLog(String logId) async {
    final db = await database;
    await db.delete('service_logs', where: 'id = ?', whereArgs: [logId]);
  }

  /// Atomically records a completed maintenance service entry and advances the
  /// appliance's `next_service_date` by `service_interval_months`.
  Future<DateTime> markServiceDone({
    required Appliance appliance,
    required DateTime completedDate,
    required String summary,
    String technicianName = '',
    String technicianPhone = '',
    double cost = 0,
    String notes = '',
  }) async {
    final db = await database;
    final nextDue = AppFormatters.addMonths(
      AppFormatters.dateOnly(completedDate),
      appliance.serviceIntervalMonths > 0 ? appliance.serviceIntervalMonths : 6,
    );

    final newLog = ServiceLog(
      id: _uuid.v4(),
      applianceId: appliance.id,
      serviceDate: completedDate,
      issueSummary: summary,
      technicianName: technicianName,
      technicianPhone: technicianPhone,
      cost: cost,
      logType: ServiceLogType.scheduledMaintenance,
      notes: notes,
    );

    await db.transaction((txn) async {
      await txn.insert(
        'service_logs',
        newLog.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.update(
        'appliances',
        {
          'next_service_date': nextDue.toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [appliance.id],
      );
    });

    return nextDue;
  }

  Future<AppSettings> loadSettings() async {
    final db = await database;
    final rows = await db.query('app_settings');
    final map = <String, String>{
      for (final r in rows) r['key'] as String: r['value'] as String,
    };
    return AppSettings.fromKeyValueMap(map);
  }

  Future<void> saveSettings(AppSettings settings) async {
    final db = await database;
    final kv = settings.toKeyValueMap();
    await db.transaction((txn) async {
      for (final entry in kv.entries) {
        await txn.insert('app_settings', {
          'key': entry.key,
          'value': entry.value,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  /// Seeds 3 realistic Indian household appliances with genuine offline bill &
  /// AMC files on first launch so the app looks rich and functional immediately.
  Future<bool> seedSampleDataIfEmpty(FileStorageService fileStorage) async {
    final db = await database;
    final countResult = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM appliances',
    );
    final existingCount = (countResult.first['cnt'] as num?)?.toInt() ?? 0;
    if (existingCount > 0) return false;

    final seededFlag = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: ['initial_seed_completed'],
    );
    if (seededFlag.isNotEmpty) return false;

    final now = DateTime.now();
    final today = AppFormatters.dateOnly(now);

    // 1) Washing Machine with active Extended Warranty (AMC) & Service History
    const wmId = 'sample-lg-washer-001';
    final wmPurchase = AppFormatters.addMonths(today, -15);
    final wmAmcExpiry = AppFormatters.addMonths(today, 21);
    final wmNextService = today.add(const Duration(days: 22));

    final wmBillPath = await fileStorage.writeSampleBillPng(
      applianceId: wmId,
      fileName: 'lg_washer_invoice.png',
      accentRgb: 0x0F766E,
    );
    final wmAmcPath = await fileStorage.writeSamplePdfDocument(
      applianceId: wmId,
      fileName: 'onsitego_amc_certificate.pdf',
      documentTitle: 'Extended Warranty & AMC Certificate',
      vendorName: 'Onsitego Care+ Plan · Policy #OSG-8849201',
      productName: 'LG 8kg AI Direct Drive Washing Machine',
      brandModel: 'LG · FHM1408BDL',
      serialOrImei: '408KWLG092817',
      dateLabel: 'Valid until ${AppFormatters.formatDate(wmAmcExpiry)}',
      amountLabel: '₹4,499 (2-Year Extended AMC)',
      bulletLines: [
        '100% parts & labor coverage for motor, PCB board, drum bearings, and pump.',
        'Zero-depreciation cashless doorstep repair with authorized LG technicians.',
        '24x7 toll-free claim helpline: 99205-99205 (keep serial number handy).',
      ],
    );

    final wmAppliance = Appliance(
      id: wmId,
      productName: 'LG 8kg Front Load Washing Machine',
      brand: 'LG',
      model: 'FHM1408BDL (AI Direct Drive)',
      serialOrImei: '408KWLG092817',
      roomOrOwner: 'Utility Area',
      category: ApplianceCategory.appliances,
      purchaseDate: wmPurchase,
      price: 36990,
      storeName: 'Croma Electronics',
      warrantyMonths: 12,
      customerCarePhone: '1800-315-9999',
      notes: '10-year motor warranty separate from comprehensive 1-year + 2-year AMC.',
      billFilePath: wmBillPath,
      serviceReminderEnabled: true,
      serviceIntervalMonths: 6,
      nextServiceDate: wmNextService,
      createdAt: now.subtract(const Duration(minutes: 3)),
      updatedAt: now.subtract(const Duration(minutes: 3)),
    );

    final wmAmc = ExtendedWarranty(
      id: 'sample-amc-wm-001',
      applianceId: wmId,
      planProvider: 'Onsitego Extended Care+',
      expiryDate: wmAmcExpiry,
      planCost: 4499,
      amcFilePath: wmAmcPath,
      notes: 'Policy #OSG-8849201 · Cashless doorstep repair',
    );

    final wmLog = ServiceLog(
      id: 'sample-log-wm-001',
      applianceId: wmId,
      serviceDate: AppFormatters.addMonths(today, -6),
      issueSummary: 'Drum descaling, inlet filter wash & vibration check',
      technicianName: 'Ramesh Verma (LG Authorized)',
      technicianPhone: '+91 98201 44510',
      cost: 650,
      logType: ServiceLogType.scheduledMaintenance,
      notes:
          'Replaced inlet mesh filter; recommended descaling every 6 months.',
    );

    // 2) Smartphone expiring soon (demonstrates Amber "Expiring Soon" + IMEI copy)
    const phoneId = 'sample-s24-ultra-002';
    final phonePurchase = today.subtract(const Duration(days: 347));
    final phoneBillPath = await fileStorage.writeSampleBillPng(
      applianceId: phoneId,
      fileName: 'samsung_s24_invoice.png',
      accentRgb: 0x1D4ED8,
    );

    final phoneAppliance = Appliance(
      id: phoneId,
      productName: 'Samsung Galaxy S24 Ultra 256GB',
      brand: 'Samsung',
      model: 'SM-S928B/DS (Titanium Gray)',
      serialOrImei: '356842109482715',
      roomOrOwner: 'Personal',
      category: ApplianceCategory.mobilePc,
      purchaseDate: phonePurchase,
      price: 119999,
      storeName: 'Samsung Brand Store',
      warrantyMonths: 12,
      customerCarePhone: '1800-407-267864',
      notes: 'GST tax invoice saved. Consider Samsung Care+ renewal before expiry.',
      billFilePath: phoneBillPath,
      serviceReminderEnabled: false,
      serviceIntervalMonths: 12,
      createdAt: now.subtract(const Duration(minutes: 2)),
      updatedAt: now.subtract(const Duration(minutes: 2)),
    );

    // 3) Split AC with active warranty + urgent 6-month periodic service reminder
    const acId = 'sample-daikin-ac-003';
    final acPurchase = AppFormatters.addMonths(today, -5);
    final acNextService = today.add(const Duration(days: 5));
    final acBillPath = await fileStorage.writeSampleBillPng(
      applianceId: acId,
      fileName: 'daikin_ac_invoice.png',
      accentRgb: 0x0E7490,
    );
    final acWarrantyPdf = await fileStorage.writeSamplePdfDocument(
      applianceId: acId,
      fileName: 'daikin_warranty_card.pdf',
      documentTitle: 'Manufacturer Warranty Registration',
      vendorName: 'Daikin Airconditioning India Pvt. Ltd.',
      productName: 'Daikin 1.5 Ton 5-Star Inverter Split AC',
      brandModel: 'Daikin · MTKM50U',
      serialOrImei: 'DKN24IN50U778412',
      dateLabel: 'Purchased ${AppFormatters.formatDate(acPurchase)}',
      amountLabel: '₹46,490',
      bulletLines: [
        '1 Year comprehensive warranty on entire unit + 5 Years on PCB + 10 Years on compressor.',
        'Recommended bi-annual high-pressure jet wash before peak summer & post-monsoon.',
        'Authorized installation invoice & copper pipe pressure test verified.',
      ],
    );

    final acAppliance = Appliance(
      id: acId,
      productName: 'Daikin 1.5 Ton 5-Star Split AC',
      brand: 'Daikin',
      model: 'MTKM50U (Inverter)',
      serialOrImei: 'DKN24IN50U778412',
      roomOrOwner: 'Master Bedroom',
      category: ApplianceCategory.appliances,
      purchaseDate: acPurchase,
      price: 46490,
      storeName: 'Reliance Digital',
      warrantyMonths: 24,
      customerCarePhone: '1860-180-3900',
      notes: 'Indoor & outdoor units serviced every 6 months.',
      billFilePath: acBillPath,
      warrantyCardPath: acWarrantyPdf,
      serviceReminderEnabled: true,
      serviceIntervalMonths: 6,
      nextServiceDate: acNextService,
      createdAt: now.subtract(const Duration(minutes: 1)),
      updatedAt: now.subtract(const Duration(minutes: 1)),
    );

    final acLog = ServiceLog(
      id: 'sample-log-ac-001',
      applianceId: acId,
      serviceDate: acPurchase.add(const Duration(days: 2)),
      issueSummary: 'Standard installation, vacuuming & nitrogen pressure test',
      technicianName: 'Suresh Nair (Daikin Pro)',
      technicianPhone: '+91 98112 77340',
      cost: 1500,
      logType: ServiceLogType.installation,
      notes: '3m copper kit + stabilizer connected.',
    );

    await db.transaction((txn) async {
      await txn.insert('appliances', wmAppliance.toMap());
      await txn.insert('extended_warranties', wmAmc.toMap());
      await txn.insert('service_logs', wmLog.toMap());

      await txn.insert('appliances', phoneAppliance.toMap());

      await txn.insert('appliances', acAppliance.toMap());
      await txn.insert('service_logs', acLog.toMap());

      await txn.insert('app_settings', {
        'key': 'initial_seed_completed',
        'value': '1',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });

    return true;
  }
}
