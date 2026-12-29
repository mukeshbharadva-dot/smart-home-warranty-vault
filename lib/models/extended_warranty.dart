class ExtendedWarranty {
  const ExtendedWarranty({
    required this.id,
    required this.applianceId,
    required this.planProvider,
    required this.expiryDate,
    required this.planCost,
    this.amcFilePath,
    this.notes = '',
  });

  final String id;
  final String applianceId;
  final String planProvider;
  final DateTime expiryDate;
  final double planCost;

  /// Relative path inside `<appDocDir>/vault_files/`.
  final String? amcFilePath;
  final String notes;

  ExtendedWarranty copyWith({
    String? id,
    String? applianceId,
    String? planProvider,
    DateTime? expiryDate,
    double? planCost,
    String? amcFilePath,
    bool clearAmcFilePath = false,
    String? notes,
  }) {
    return ExtendedWarranty(
      id: id ?? this.id,
      applianceId: applianceId ?? this.applianceId,
      planProvider: planProvider ?? this.planProvider,
      expiryDate: expiryDate ?? this.expiryDate,
      planCost: planCost ?? this.planCost,
      amcFilePath: clearAmcFilePath ? null : (amcFilePath ?? this.amcFilePath),
      notes: notes ?? this.notes,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'appliance_id': applianceId,
      'plan_provider': planProvider,
      'expiry_date': expiryDate.toIso8601String(),
      'plan_cost': planCost,
      'amc_file_path': amcFilePath,
      'notes': notes,
    };
  }

  factory ExtendedWarranty.fromMap(Map<String, Object?> map) {
    return ExtendedWarranty(
      id: map['id'] as String,
      applianceId: map['appliance_id'] as String,
      planProvider: map['plan_provider'] as String? ?? '',
      expiryDate: DateTime.parse(map['expiry_date'] as String),
      planCost: (map['plan_cost'] as num?)?.toDouble() ?? 0,
      amcFilePath: map['amc_file_path'] as String?,
      notes: map['notes'] as String? ?? '',
    );
  }
}
