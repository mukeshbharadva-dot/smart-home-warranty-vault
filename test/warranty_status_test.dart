import 'package:flutter_test/flutter_test.dart';
import 'package:smart_home_warranty_vault/models/appliance.dart';
import 'package:smart_home_warranty_vault/models/appliance_bundle.dart';
import 'package:smart_home_warranty_vault/models/extended_warranty.dart';
import 'package:smart_home_warranty_vault/utils/formatters.dart';

void main() {
  Appliance makeAppliance({
    required DateTime purchaseDate,
    int warrantyMonths = 12,
  }) {
    final now = DateTime(2026, 1, 1);
    return Appliance(
      id: 'item-1',
      productName: 'Test Appliance',
      brand: 'Daikin',
      model: 'MTKM50U',
      serialOrImei: 'SN123456',
      roomOrOwner: 'Master Bedroom',
      category: ApplianceCategory.appliances,
      purchaseDate: purchaseDate,
      price: 46490,
      storeName: 'Reliance Digital',
      warrantyMonths: warrantyMonths,
      customerCarePhone: '1860-180-3900',
      createdAt: now,
      updatedAt: now,
    );
  }

  group('WarrantyStatus & AppFormatters', () {
    final refDate = DateTime(2026, 6, 1);

    test('returns Green (Active) when standard warranty has >30 days left', () {
      final bundle = ApplianceBundle(
        appliance: makeAppliance(
          purchaseDate: DateTime(2026, 1, 1),
          warrantyMonths: 12,
        ),
      );
      expect(
        bundle.status(leadDays: 30, referenceDate: refDate),
        WarrantyStatus.active,
      );
    });

    test('returns Amber (Expiring Soon) when within leadDays', () {
      final bundle = ApplianceBundle(
        appliance: makeAppliance(
          purchaseDate: DateTime(2025, 6, 20),
          warrantyMonths: 12,
        ),
      );
      expect(
        bundle.status(leadDays: 30, referenceDate: refDate),
        WarrantyStatus.expiringSoon,
      );
    });

    test(
      'returns Blue (Under AMC) when active AMC extends beyond standard',
      () {
        final app = makeAppliance(
          purchaseDate: DateTime(2025, 1, 1),
          warrantyMonths: 12,
        );
        final bundle = ApplianceBundle(
          appliance: app,
          extendedWarranty: ExtendedWarranty(
            id: 'amc-1',
            applianceId: app.id,
            planProvider: 'Onsitego',
            expiryDate: DateTime(2028, 1, 1),
            planCost: 4499,
          ),
        );
        expect(
          bundle.status(leadDays: 30, referenceDate: refDate),
          WarrantyStatus.underAmc,
        );
      },
    );

    test('returns Red (Expired) when both standard and AMC have passed', () {
      final bundle = ApplianceBundle(
        appliance: makeAppliance(
          purchaseDate: DateTime(2024, 1, 1),
          warrantyMonths: 12,
        ),
      );
      expect(
        bundle.status(leadDays: 30, referenceDate: refDate),
        WarrantyStatus.expired,
      );
    });

    test('clamps month-end calendar math cleanly', () {
      expect(
        AppFormatters.addMonths(DateTime(2025, 1, 31), 1),
        DateTime(2025, 2, 28),
      );
      expect(
        AppFormatters.addMonths(DateTime(2024, 1, 31), 1),
        DateTime(2024, 2, 29),
      );
    });
  });
}
