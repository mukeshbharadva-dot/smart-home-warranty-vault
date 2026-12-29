import '../utils/formatters.dart';
import 'appliance.dart';
import 'extended_warranty.dart';
import 'service_log.dart';

/// Aggregate entity joining an [Appliance] with its optional [ExtendedWarranty]
/// and chronological [ServiceLog] entries.
class ApplianceBundle {
  const ApplianceBundle({
    required this.appliance,
    this.extendedWarranty,
    this.serviceLogs = const [],
  });

  final Appliance appliance;
  final ExtendedWarranty? extendedWarranty;
  final List<ServiceLog> serviceLogs;

  DateTime get standardExpiryDate => appliance.standardExpiryDate;

  DateTime? get amcExpiryDate => extendedWarranty != null
      ? AppFormatters.dateOnly(extendedWarranty!.expiryDate)
      : null;

  /// Effective protection end date across Standard Warranty and Extended AMC.
  DateTime get effectiveExpiryDate {
    final std = standardExpiryDate;
    final amc = amcExpiryDate;
    if (amc != null && amc.isAfter(std)) {
      return amc;
    }
    return std;
  }

  bool get hasActiveAmc {
    final amc = amcExpiryDate;
    if (amc == null) return false;
    final today = AppFormatters.dateOnly(DateTime.now());
    return !amc.isBefore(today);
  }

  int daysRemaining({DateTime? referenceDate}) {
    final today = AppFormatters.dateOnly(referenceDate ?? DateTime.now());
    return effectiveExpiryDate.difference(today).inDays;
  }

  /// Resolves color-coded warranty status pill deterministically:
  /// - Red: Effective coverage has expired (`daysLeft < 0`)
  /// - Amber: Effective coverage expires within [leadDays] (`0..leadDays`)
  /// - Blue: Active Extended Warranty / AMC covers beyond standard warranty
  ///         (or standard already expired while AMC is active)
  /// - Green: Standard warranty active with > [leadDays] remaining
  WarrantyStatus status({int leadDays = 30, DateTime? referenceDate}) {
    final today = AppFormatters.dateOnly(referenceDate ?? DateTime.now());
    final effExpiry = effectiveExpiryDate;
    final daysLeft = effExpiry.difference(today).inDays;

    if (daysLeft < 0) {
      return WarrantyStatus.expired;
    }
    if (daysLeft <= leadDays) {
      return WarrantyStatus.expiringSoon;
    }
    final amc = amcExpiryDate;
    if (amc != null &&
        !amc.isBefore(today) &&
        amc.isAfter(standardExpiryDate)) {
      return WarrantyStatus.underAmc;
    }
    return WarrantyStatus.active;
  }

  double get totalServiceCost =>
      serviceLogs.fold(0.0, (sum, log) => sum + log.cost);

  double get totalOwnershipCost =>
      appliance.price + (extendedWarranty?.planCost ?? 0) + totalServiceCost;

  ApplianceBundle copyWith({
    Appliance? appliance,
    ExtendedWarranty? extendedWarranty,
    bool clearExtendedWarranty = false,
    List<ServiceLog>? serviceLogs,
  }) {
    return ApplianceBundle(
      appliance: appliance ?? this.appliance,
      extendedWarranty: clearExtendedWarranty
          ? null
          : (extendedWarranty ?? this.extendedWarranty),
      serviceLogs: serviceLogs ?? this.serviceLogs,
    );
  }
}
