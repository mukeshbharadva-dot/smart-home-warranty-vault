enum ServiceLogType {
  scheduledMaintenance('Periodic Service'),
  repair('Repair'),
  inspection('Inspection'),
  installation('Installation');

  const ServiceLogType(this.label);

  final String label;

  static ServiceLogType fromKey(String key) {
    return ServiceLogType.values.firstWhere(
      (t) => t.name == key || t.label.toLowerCase() == key.toLowerCase(),
      orElse: () => ServiceLogType.repair,
    );
  }
}

class ServiceLog {
  const ServiceLog({
    required this.id,
    required this.applianceId,
    required this.serviceDate,
    required this.issueSummary,
    this.technicianName = '',
    this.technicianPhone = '',
    this.cost = 0,
    this.logType = ServiceLogType.repair,
    this.notes = '',
  });

  final String id;
  final String applianceId;
  final DateTime serviceDate;
  final String issueSummary;
  final String technicianName;
  final String technicianPhone;
  final double cost;
  final ServiceLogType logType;
  final String notes;

  ServiceLog copyWith({
    String? id,
    String? applianceId,
    DateTime? serviceDate,
    String? issueSummary,
    String? technicianName,
    String? technicianPhone,
    double? cost,
    ServiceLogType? logType,
    String? notes,
  }) {
    return ServiceLog(
      id: id ?? this.id,
      applianceId: applianceId ?? this.applianceId,
      serviceDate: serviceDate ?? this.serviceDate,
      issueSummary: issueSummary ?? this.issueSummary,
      technicianName: technicianName ?? this.technicianName,
      technicianPhone: technicianPhone ?? this.technicianPhone,
      cost: cost ?? this.cost,
      logType: logType ?? this.logType,
      notes: notes ?? this.notes,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'appliance_id': applianceId,
      'service_date': serviceDate.toIso8601String(),
      'issue_summary': issueSummary,
      'technician_name': technicianName,
      'technician_phone': technicianPhone,
      'cost': cost,
      'log_type': logType.name,
      'notes': notes,
    };
  }

  factory ServiceLog.fromMap(Map<String, Object?> map) {
    return ServiceLog(
      id: map['id'] as String,
      applianceId: map['appliance_id'] as String,
      serviceDate: DateTime.parse(map['service_date'] as String),
      issueSummary: map['issue_summary'] as String? ?? '',
      technicianName: map['technician_name'] as String? ?? '',
      technicianPhone: map['technician_phone'] as String? ?? '',
      cost: (map['cost'] as num?)?.toDouble() ?? 0,
      logType: ServiceLogType.fromKey(map['log_type'] as String? ?? 'repair'),
      notes: map['notes'] as String? ?? '',
    );
  }
}
