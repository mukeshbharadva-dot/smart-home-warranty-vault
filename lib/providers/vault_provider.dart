import 'dart:io';

import 'package:flutter/material.dart';

import '../models/app_settings.dart';
import '../models/appliance.dart';
import '../models/appliance_bundle.dart';
import '../models/extended_warranty.dart';
import '../models/reminder_item.dart';
import '../models/service_log.dart';
import '../services/auth_service.dart';
import '../services/backup_service.dart';
import '../services/claim_kit_pdf_service.dart';
import '../services/database_service.dart';
import '../services/file_storage_service.dart';
import '../services/notification_service.dart';
import '../services/ocr_service.dart';
import '../utils/formatters.dart';

class VaultProvider extends ChangeNotifier {
  VaultProvider({
    DatabaseService? databaseService,
    FileStorageService? fileStorageService,
    AuthService? authService,
    OcrService? ocrService,
    NotificationService? notificationService,
    bool enableNotifications = true,
  }) : databaseService = databaseService ?? DatabaseService(),
       fileStorageService = fileStorageService ?? FileStorageService(),
       authService = authService ?? AuthService(),
       ocrService = ocrService ?? OcrService(),
       _notificationService =
           notificationService ?? NotificationService.instance,
       _enableNotifications = enableNotifications {
    claimKitPdfService = ClaimKitPdfService(
      fileStorage: this.fileStorageService,
    );
    backupService = BackupService(
      databaseService: this.databaseService,
      fileStorageService: this.fileStorageService,
    );
  }

  final DatabaseService databaseService;
  final FileStorageService fileStorageService;
  final AuthService authService;
  final OcrService ocrService;
  final NotificationService _notificationService;
  final bool _enableNotifications;

  late final ClaimKitPdfService claimKitPdfService;
  late final BackupService backupService;

  List<ApplianceBundle> _bundles = [];
  AppSettings _settings = const AppSettings();
  bool _isLoading = true;
  bool _isUnlocked = true;
  String? _errorMessage;

  String _searchQuery = '';
  ApplianceCategory? _selectedCategory;
  String? _selectedRoomTag;

  List<ApplianceBundle> get allBundles => List.unmodifiable(_bundles);
  AppSettings get settings => _settings;
  bool get isLoading => _isLoading;
  bool get isUnlocked => _isUnlocked;
  String? get errorMessage => _errorMessage;
  String get searchQuery => _searchQuery;
  ApplianceCategory? get selectedCategory => _selectedCategory;
  String? get selectedRoomTag => _selectedRoomTag;

  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await databaseService.seedSampleDataIfEmpty(fileStorageService);
      _settings = await databaseService.loadSettings();
      _bundles = await databaseService.fetchAllBundles();
      _isUnlocked = !_settings.biometricLockEnabled;

      if (_enableNotifications) {
        await _notificationService.rescheduleAll(_bundles, _settings);
      }
    } catch (e) {
      _errorMessage = 'Failed to load vault: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void markUnlocked() {
    if (!_isUnlocked) {
      _isUnlocked = true;
      notifyListeners();
    }
  }

  void lockIfEnabled() {
    if (_settings.biometricLockEnabled && _isUnlocked) {
      _isUnlocked = false;
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setSelectedCategory(ApplianceCategory? category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void setSelectedRoomTag(String? roomTag) {
    _selectedRoomTag = roomTag;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedCategory = null;
    _selectedRoomTag = null;
    notifyListeners();
  }

  List<String> get distinctRoomTags {
    final set = <String>{};
    for (final b in _bundles) {
      final tag = b.appliance.roomOrOwner.trim();
      if (tag.isNotEmpty) set.add(tag);
    }
    final list = set.toList()..sort();
    return list;
  }

  List<ApplianceBundle> get filteredBundles {
    final q = _searchQuery.trim().toLowerCase();
    return _bundles.where((bundle) {
      final item = bundle.appliance;
      if (_selectedCategory != null && item.category != _selectedCategory) {
        return false;
      }
      if (_selectedRoomTag != null &&
          item.roomOrOwner.trim().toLowerCase() !=
              _selectedRoomTag!.trim().toLowerCase()) {
        return false;
      }
      if (q.isEmpty) return true;
      return item.productName.toLowerCase().contains(q) ||
          item.brand.toLowerCase().contains(q) ||
          item.model.toLowerCase().contains(q) ||
          item.serialOrImei.toLowerCase().contains(q) ||
          item.storeName.toLowerCase().contains(q) ||
          item.roomOrOwner.toLowerCase().contains(q) ||
          item.notes.toLowerCase().contains(q) ||
          (bundle.extendedWarranty?.planProvider.toLowerCase().contains(q) ??
              false);
    }).toList();
  }

  ApplianceBundle? bundleById(String id) {
    for (final b in _bundles) {
      if (b.appliance.id == id) return b;
    }
    return null;
  }

  /// Sum of prices for appliances currently protected (Active, Under AMC, or Expiring Soon).
  double get totalProtectedAssetValue {
    return _bundles
        .where(
          (b) =>
              b.status(leadDays: _settings.alertLeadDays) !=
              WarrantyStatus.expired,
        )
        .fold(0.0, (sum, b) => sum + b.appliance.price);
  }

  double get totalAllAssetValue =>
      _bundles.fold(0.0, (sum, b) => sum + b.appliance.price);

  double get totalAmcInvestment =>
      _bundles.fold(0.0, (sum, b) => sum + (b.extendedWarranty?.planCost ?? 0));

  double get totalServiceSpend =>
      _bundles.fold(0.0, (sum, b) => sum + b.totalServiceCost);

  int get expiringSoonCount => _bundles
      .where(
        (b) =>
            b.status(leadDays: _settings.alertLeadDays) ==
            WarrantyStatus.expiringSoon,
      )
      .length;

  int get activeCoverageCount => _bundles
      .where(
        (b) =>
            b.status(leadDays: _settings.alertLeadDays) !=
            WarrantyStatus.expired,
      )
      .length;

  Map<ApplianceCategory, double> get spendingByCategory {
    final map = <ApplianceCategory, double>{};
    for (final b in _bundles) {
      map[b.appliance.category] =
          (map[b.appliance.category] ?? 0) + b.appliance.price;
    }
    return map;
  }

  Map<ApplianceCategory, int> get countByCategory {
    final map = <ApplianceCategory, int>{};
    for (final b in _bundles) {
      map[b.appliance.category] = (map[b.appliance.category] ?? 0) + 1;
    }
    return map;
  }

  /// All upcoming warranty expirations, AMC expirations, and periodic
  /// maintenance tasks sorted by urgency (most overdue / soonest first).
  List<ReminderItem> upcomingReminders({DateTime? referenceDate}) {
    final today = AppFormatters.dateOnly(referenceDate ?? DateTime.now());
    final items = <ReminderItem>[];

    for (final bundle in _bundles) {
      final app = bundle.appliance;
      final stdExpiry = bundle.standardExpiryDate;
      final stdDays = stdExpiry.difference(today).inDays;

      // Include standard expiry if within past 30 days (recently expired) or future
      if (stdDays >= -30) {
        items.add(
          ReminderItem(
            id: '${app.id}_std',
            bundle: bundle,
            kind: ReminderKind.standardExpiry,
            dueDate: stdExpiry,
            daysUntilDue: stdDays,
            title: '${app.productName} · Standard Warranty',
            subtitle:
                '${app.brand} · ${app.roomOrOwner} · Expires ${AppFormatters.formatDate(stdExpiry)}',
          ),
        );
      }

      if (bundle.extendedWarranty != null) {
        final amc = bundle.extendedWarranty!;
        final amcExpiry = AppFormatters.dateOnly(amc.expiryDate);
        final amcDays = amcExpiry.difference(today).inDays;
        if (amcDays >= -30) {
          items.add(
            ReminderItem(
              id: '${app.id}_amc',
              bundle: bundle,
              kind: ReminderKind.amcExpiry,
              dueDate: amcExpiry,
              daysUntilDue: amcDays,
              title: '${app.productName} · ${amc.planProvider}',
              subtitle:
                  'Extended AMC · ${app.roomOrOwner} · Expires ${AppFormatters.formatDate(amcExpiry)}',
            ),
          );
        }
      }

      if (app.serviceReminderEnabled && app.nextServiceDate != null) {
        final serviceDate = AppFormatters.dateOnly(app.nextServiceDate!);
        final serviceDays = serviceDate.difference(today).inDays;
        items.add(
          ReminderItem(
            id: '${app.id}_svc',
            bundle: bundle,
            kind: ReminderKind.periodicService,
            dueDate: serviceDate,
            daysUntilDue: serviceDays,
            title: '${app.productName} · Periodic Service',
            subtitle:
                'Every ${app.serviceIntervalMonths} months · ${app.roomOrOwner} · Due ${AppFormatters.formatDate(serviceDate)}',
          ),
        );
      }
    }

    items.sort((a, b) => a.daysUntilDue.compareTo(b.daysUntilDue));
    return items;
  }

  int get urgentReminderBadgeCount {
    return upcomingReminders()
        .where((r) => r.daysUntilDue <= _settings.alertLeadDays)
        .length;
  }

  Future<void> saveAppliance({
    required Appliance appliance,
    ExtendedWarranty? extendedWarranty,
  }) async {
    await databaseService.upsertAppliance(
      appliance: appliance,
      extendedWarranty: extendedWarranty,
    );
    _bundles = await databaseService.fetchAllBundles();
    final updatedBundle = bundleById(appliance.id);
    if (_enableNotifications && updatedBundle != null) {
      await _notificationService.scheduleForBundle(updatedBundle, _settings);
    }
    notifyListeners();
  }

  Future<void> deleteAppliance(String applianceId) async {
    await databaseService.deleteAppliance(applianceId);
    await fileStorageService.deleteApplianceFolder(applianceId);
    if (_enableNotifications) {
      await _notificationService.cancelForAppliance(applianceId);
    }
    _bundles = await databaseService.fetchAllBundles();
    notifyListeners();
  }

  Future<void> addServiceLog(ServiceLog log) async {
    await databaseService.insertServiceLog(log);
    _bundles = await databaseService.fetchAllBundles();
    notifyListeners();
  }

  Future<void> deleteServiceLog(String logId) async {
    await databaseService.deleteServiceLog(logId);
    _bundles = await databaseService.fetchAllBundles();
    notifyListeners();
  }

  Future<DateTime> markServiceDone({
    required Appliance appliance,
    required DateTime completedDate,
    required String summary,
    String technicianName = '',
    String technicianPhone = '',
    double cost = 0,
    String notes = '',
  }) async {
    final nextDue = await databaseService.markServiceDone(
      appliance: appliance,
      completedDate: completedDate,
      summary: summary,
      technicianName: technicianName,
      technicianPhone: technicianPhone,
      cost: cost,
      notes: notes,
    );
    _bundles = await databaseService.fetchAllBundles();
    final updatedBundle = bundleById(appliance.id);
    if (_enableNotifications && updatedBundle != null) {
      await _notificationService.scheduleForBundle(updatedBundle, _settings);
    }
    notifyListeners();
    return nextDue;
  }

  Future<void> updateSettings(AppSettings updated) async {
    final leadTimeChanged = updated.alertLeadDays != _settings.alertLeadDays;
    _settings = updated;
    await databaseService.saveSettings(updated);
    if (_enableNotifications && leadTimeChanged) {
      await _notificationService.rescheduleAll(_bundles, _settings);
    }
    notifyListeners();
  }

  Future<BackupExportResult> exportVaultBackup({String? passphrase}) {
    return backupService.exportVault(passphrase: passphrase);
  }

  Future<BackupRestoreResult> restoreVaultBackup({
    required File backupFile,
    String? passphrase,
  }) async {
    final result = await backupService.restoreVault(
      backupFile: backupFile,
      passphrase: passphrase,
    );
    _settings = await databaseService.loadSettings();
    _bundles = await databaseService.fetchAllBundles();
    if (_enableNotifications) {
      await _notificationService.rescheduleAll(_bundles, _settings);
    }
    notifyListeners();
    return result;
  }
}
