import 'package:flutter_test/flutter_test.dart';
import 'package:smart_home_warranty_vault/services/ocr_service.dart';

void main() {
  group('ReceiptParser (Offline OCR Extraction)', () {
    test('extracts Indian tax invoice date, INR grand total, and serial', () {
      const sampleReceipt = '''
        CROMA RETAIL LIMITED
        TAX INVOICE #CR-2025-8812
        Invoice Date: 14/08/2025
        Product: LG 8kg AI Direct Drive Front Load Washer
        Model: FHM1408BDL
        Serial No: 408KWLG092817
        Subtotal: Rs. 31,347.46
        CGST 9%: Rs. 2,821.27
        SGST 9%: Rs. 2,821.27
        Grand Total: ₹ 36,990.00
      ''';

      final result = ReceiptParser.parse(sampleReceipt);
      expect(result.purchaseDate, DateTime(2025, 8, 14));
      expect(result.totalAmount, 36990.0);
      expect(result.serialOrImei, '408KWLG092817');
      expect(result.matchedFields.length, 3);
    });

    test('extracts smartphone 15-digit IMEI and textual date format', () {
      const mobileBill = '''
        Samsung Experience Store
        Date: 05 Nov 2025
        Galaxy S24 Ultra 256GB Titanium Gray
        IMEI 1: 356842109482715
        Net Payable: Rs. 1,19,999/-
      ''';

      final result = ReceiptParser.parse(mobileBill);
      expect(result.purchaseDate, DateTime(2025, 11, 5));
      expect(result.totalAmount, 119999.0);
      expect(result.serialOrImei, '356842109482715');
    });

    test('handles ISO dates and S/N shorthand cleanly', () {
      const acBill = '''
        Reliance Digital
        Bill Date: 2026-03-19
        Daikin 1.5T Split AC MTKM50U
        S/N: DKN24IN50U778412
        Total Amount
        INR 46,490
      ''';

      final result = ReceiptParser.parse(acBill);
      expect(result.purchaseDate, DateTime(2026, 3, 19));
      expect(result.totalAmount, 46490.0);
      expect(result.serialOrImei, 'DKN24IN50U778412');
    });
  });
}
