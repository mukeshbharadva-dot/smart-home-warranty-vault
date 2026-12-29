import 'package:flutter/material.dart';

import '../utils/formatters.dart';

enum ApplianceCategory {
  kitchen('Kitchen', Icons.kitchen_rounded),
  mobilePc('Mobile & PC', Icons.devices_rounded),
  appliances('Appliances', Icons.home_max_rounded),
  vehicles('Vehicles', Icons.directions_car_rounded),
  other('Other', Icons.inventory_2_rounded);

  const ApplianceCategory(this.label, this.icon);

  final String label;
  final IconData icon;

  static ApplianceCategory fromKey(String key) {
    return ApplianceCategory.values.firstWhere(
      (c) => c.name == key || c.label.toLowerCase() == key.toLowerCase(),
      orElse: () => ApplianceCategory.other,
    );
  }
}

enum WarrantyStatus {
  active('Active'),
  underAmc('Under AMC'),
  expiringSoon('Expiring Soon'),
  expired('Expired');

  const WarrantyStatus(this.label);

  final String label;
}

class Appliance {
  const Appliance({
    required this.id,
    required this.productName,
    required this.brand,
    required this.model,
    required this.serialOrImei,
    required this.roomOrOwner,
    required this.category,
    required this.purchaseDate,
    required this.price,
    required this.storeName,
    required this.warrantyMonths,
    required this.customerCarePhone,
    this.notes = '',
    this.billFilePath,
    this.warrantyCardPath,
    this.serviceReminderEnabled = false,
    this.serviceIntervalMonths = 6,
    this.nextServiceDate,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String productName;
  final String brand;
  final String model;
  final String serialOrImei;
  final String roomOrOwner;
  final ApplianceCategory category;
  final DateTime purchaseDate;
  final double price;
  final String storeName;
  final int warrantyMonths;
  final String customerCarePhone;
  final String notes;

  /// Relative path inside `<appDocDir>/vault_files/`.
  final String? billFilePath;

  /// Relative path inside `<appDocDir>/vault_files/`.
  final String? warrantyCardPath;

  final bool serviceReminderEnabled;
  final int serviceIntervalMonths;
  final DateTime? nextServiceDate;
  final DateTime createdAt;
  final DateTime updatedAt;

  DateTime get standardExpiryDate => AppFormatters.addMonths(
    AppFormatters.dateOnly(purchaseDate),
    warrantyMonths,
  );

  String get brandInitials {
    final clean = brand.trim();
    if (clean.isEmpty) return 'AP';
    final words = clean.split(RegExp(r'\s+'));
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    return clean.substring(0, clean.length >= 2 ? 2 : 1).toUpperCase();
  }

  Appliance copyWith({
    String? id,
    String? productName,
    String? brand,
    String? model,
    String? serialOrImei,
    String? roomOrOwner,
    ApplianceCategory? category,
    DateTime? purchaseDate,
    double? price,
    String? storeName,
    int? warrantyMonths,
    String? customerCarePhone,
    String? notes,
    String? billFilePath,
    bool clearBillFilePath = false,
    String? warrantyCardPath,
    bool clearWarrantyCardPath = false,
    bool? serviceReminderEnabled,
    int? serviceIntervalMonths,
    DateTime? nextServiceDate,
    bool clearNextServiceDate = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Appliance(
      id: id ?? this.id,
      productName: productName ?? this.productName,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      serialOrImei: serialOrImei ?? this.serialOrImei,
      roomOrOwner: roomOrOwner ?? this.roomOrOwner,
      category: category ?? this.category,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      price: price ?? this.price,
      storeName: storeName ?? this.storeName,
      warrantyMonths: warrantyMonths ?? this.warrantyMonths,
      customerCarePhone: customerCarePhone ?? this.customerCarePhone,
      notes: notes ?? this.notes,
      billFilePath: clearBillFilePath
          ? null
          : (billFilePath ?? this.billFilePath),
      warrantyCardPath: clearWarrantyCardPath
          ? null
          : (warrantyCardPath ?? this.warrantyCardPath),
      serviceReminderEnabled:
          serviceReminderEnabled ?? this.serviceReminderEnabled,
      serviceIntervalMonths:
          serviceIntervalMonths ?? this.serviceIntervalMonths,
      nextServiceDate: clearNextServiceDate
          ? null
          : (nextServiceDate ?? this.nextServiceDate),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'product_name': productName,
      'brand': brand,
      'model': model,
      'serial_or_imei': serialOrImei,
      'room_or_owner': roomOrOwner,
      'category': category.name,
      'purchase_date': purchaseDate.toIso8601String(),
      'price': price,
      'store_name': storeName,
      'warranty_months': warrantyMonths,
      'customer_care_phone': customerCarePhone,
      'notes': notes,
      'bill_file_path': billFilePath,
      'warranty_card_path': warrantyCardPath,
      'service_reminder_enabled': serviceReminderEnabled ? 1 : 0,
      'service_interval_months': serviceIntervalMonths,
      'next_service_date': nextServiceDate?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory Appliance.fromMap(Map<String, Object?> map) {
    return Appliance(
      id: map['id'] as String,
      productName: map['product_name'] as String,
      brand: map['brand'] as String? ?? '',
      model: map['model'] as String? ?? '',
      serialOrImei: map['serial_or_imei'] as String? ?? '',
      roomOrOwner: map['room_or_owner'] as String? ?? 'Home',
      category: ApplianceCategory.fromKey(
        map['category'] as String? ?? 'other',
      ),
      purchaseDate: DateTime.parse(map['purchase_date'] as String),
      price: (map['price'] as num?)?.toDouble() ?? 0,
      storeName: map['store_name'] as String? ?? '',
      warrantyMonths: (map['warranty_months'] as num?)?.toInt() ?? 12,
      customerCarePhone: map['customer_care_phone'] as String? ?? '',
      notes: map['notes'] as String? ?? '',
      billFilePath: map['bill_file_path'] as String?,
      warrantyCardPath: map['warranty_card_path'] as String?,
      serviceReminderEnabled:
          ((map['service_reminder_enabled'] as num?)?.toInt() ?? 0) == 1,
      serviceIntervalMonths:
          (map['service_interval_months'] as num?)?.toInt() ?? 6,
      nextServiceDate: map['next_service_date'] != null
          ? DateTime.parse(map['next_service_date'] as String)
          : null,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}
