import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../models/app_settings.dart';
import '../models/appliance_bundle.dart';
import '../utils/formatters.dart';
import 'file_storage_service.dart';

class ClaimKitPdfService {
  ClaimKitPdfService({required FileStorageService fileStorage})
    : _fileStorage = fileStorage;

  final FileStorageService _fileStorage;

  /// Generates a complete multi-page Warranty Claim Kit PDF as bytes:
  /// - Page 1: Product specifications, Serial/IMEI highlight, purchase &
  ///   warranty/AMC coverage summary, customer care details, and service log.
  /// - Attachment pages: Embedded bill photo, warranty card, and AMC pages.
  Future<Uint8List> generateClaimKitBytes({
    required ApplianceBundle bundle,
    required AppSettings settings,
    bool rasterizeAttachedPdfs = true,
  }) async {
    final appliance = bundle.appliance;
    final amc = bundle.extendedWarranty;
    final status = bundle.status(leadDays: settings.alertLeadDays);
    final doc = pw.Document(
      title: '${appliance.productName} — Warranty Claim Kit',
      author: 'Smart Home & Warranty Vault Pro',
    );

    final accent = PdfColor.fromHex('#0F766E');
    final slateDark = PdfColor.fromHex('#0F172A');
    final slateMuted = PdfColor.fromHex('#475569');
    final borderGrey = PdfColor.fromHex('#CBD5E1');
    final tintBg = PdfColor.fromHex('#F0FDFA');

    // Page 1: Executive Warranty Claim Summary
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(
              color: accent,
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'WARRANTY CLAIM KIT',
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        appliance.productName,
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.white,
                    borderRadius: pw.BorderRadius.circular(20),
                  ),
                  child: pw.Text(
                    status.label.toUpperCase(),
                    style: pw.TextStyle(
                      color: accent,
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Highlighted Serial / IMEI Box
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: tintBg,
              border: pw.Border.all(color: accent, width: 1),
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'SERIAL / IMEI NUMBER',
                      style: pw.TextStyle(
                        fontSize: 9,
                        color: slateMuted,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      appliance.serialOrImei.isEmpty
                          ? 'Not recorded'
                          : appliance.serialOrImei,
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: slateDark,
                        font: pw.Font.courierBold(),
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'CUSTOMER CARE',
                      style: pw.TextStyle(
                        fontSize: 9,
                        color: slateMuted,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 3),
                    pw.Text(
                      appliance.customerCarePhone.isEmpty
                          ? '—'
                          : appliance.customerCarePhone,
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        color: slateDark,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Product & Purchase Details Table
          pw.Text(
            'Product & Purchase Specifications',
            style: pw.TextStyle(
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
              color: slateDark,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Table(
            border: pw.TableBorder.all(color: borderGrey, width: 0.7),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.2),
              1: pw.FlexColumnWidth(2.2),
            },
            children: [
              _specRow(
                'Brand & Model',
                '${appliance.brand} ${appliance.model}'.trim(),
              ),
              _specRow(
                'Category / Room',
                '${appliance.category.label} · ${appliance.roomOrOwner}',
              ),
              _specRow(
                'Purchase Date',
                AppFormatters.formatDate(appliance.purchaseDate),
              ),
              _specRow(
                'Purchase Price',
                AppFormatters.formatCurrency(
                  appliance.price,
                  currencyCode: settings.currencyCode,
                  currencySymbol: settings.currencySymbol,
                ),
              ),
              _specRow(
                'Store / Dealer',
                appliance.storeName.isEmpty ? '—' : appliance.storeName,
              ),
              _specRow(
                'Standard Warranty',
                '${appliance.warrantyMonths} months (Valid until ${AppFormatters.formatDate(bundle.standardExpiryDate)})',
              ),
              if (amc != null) ...[
                _specRow('Extended Warranty / AMC', amc.planProvider),
                _specRow(
                  'AMC Expiry & Cost',
                  '${AppFormatters.formatDate(amc.expiryDate)} · ${AppFormatters.formatCurrency(amc.planCost, currencyCode: settings.currencyCode, currencySymbol: settings.currencySymbol)}',
                ),
              ],
              if (appliance.notes.trim().isNotEmpty)
                _specRow('Notes', appliance.notes.trim()),
            ],
          ),

          if (bundle.serviceLogs.isNotEmpty) ...[
            pw.SizedBox(height: 18),
            pw.Text(
              'Service & Repair History (${bundle.serviceLogs.length})',
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: slateDark,
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Table(
              border: pw.TableBorder.all(color: borderGrey, width: 0.7),
              columnWidths: const {
                0: pw.FlexColumnWidth(1.1),
                1: pw.FlexColumnWidth(2.2),
                2: pw.FlexColumnWidth(1.3),
                3: pw.FlexColumnWidth(0.9),
              },
              children: [
                pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#F1F5F9'),
                  ),
                  children: ['Date', 'Work / Issue', 'Technician', 'Cost']
                      .map(
                        (h) => pw.Padding(
                          padding: const pw.EdgeInsets.all(6),
                          child: pw.Text(
                            h,
                            style: pw.TextStyle(
                              fontWeight: pw.FontWeight.bold,
                              fontSize: 9,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                ...bundle.serviceLogs.map(
                  (log) => pw.TableRow(
                    children: [
                      _cell(AppFormatters.formatDate(log.serviceDate)),
                      _cell('${log.logType.label}: ${log.issueSummary}'),
                      _cell(
                        [
                          log.technicianName,
                          log.technicianPhone,
                        ].where((s) => s.trim().isNotEmpty).join('\n'),
                      ),
                      _cell(
                        AppFormatters.formatCurrency(
                          log.cost,
                          currencyCode: settings.currencyCode,
                          currencySymbol: settings.currencySymbol,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],

          pw.SizedBox(height: 18),
          pw.Divider(color: borderGrey),
          pw.Text(
            'Generated on ${AppFormatters.formatDate(DateTime.now())} via Smart Home & Warranty Vault Pro (100% Offline Vault).',
            style: pw.TextStyle(fontSize: 9, color: slateMuted),
          ),
        ],
      ),
    );

    // Append attached bills, warranty card, and AMC documents
    await _appendAttachmentPages(
      doc: doc,
      title: 'Attached Document: Standard Purchase Invoice / Bill',
      relativePath: appliance.billFilePath,
      rasterizePdf: rasterizeAttachedPdfs,
    );
    await _appendAttachmentPages(
      doc: doc,
      title: 'Attached Document: Manufacturer Warranty Card',
      relativePath: appliance.warrantyCardPath,
      rasterizePdf: rasterizeAttachedPdfs,
    );
    if (amc != null) {
      await _appendAttachmentPages(
        doc: doc,
        title:
            'Attached Document: Extended Warranty / AMC (${amc.planProvider})',
        relativePath: amc.amcFilePath,
        rasterizePdf: rasterizeAttachedPdfs,
      );
    }

    return doc.save();
  }

  /// Generates the Claim Kit PDF, saves it to temporary storage, and invokes
  /// the native share sheet (WhatsApp, Email, Drive, etc.).
  Future<File> generateAndShareClaimKit({
    required ApplianceBundle bundle,
    required AppSettings settings,
  }) async {
    final pdfBytes = await generateClaimKitBytes(
      bundle: bundle,
      settings: settings,
    );
    final tempDir = await getTemporaryDirectory();
    final safeName = bundle.appliance.productName
        .replaceAll(RegExp(r'[^a-zA-Z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final outPath = p.join(
      tempDir.path,
      'ClaimKit_${safeName.isEmpty ? 'Appliance' : safeName}.pdf',
    );
    final file = File(outPath);
    await file.writeAsBytes(pdfBytes, flush: true);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: 'Warranty Claim Kit — ${bundle.appliance.productName}',
      text:
          'Warranty Claim Kit for ${bundle.appliance.productName} '
          '(Serial/IMEI: ${bundle.appliance.serialOrImei.isEmpty ? 'N/A' : bundle.appliance.serialOrImei})',
    );
    return file;
  }

  Future<void> _appendAttachmentPages({
    required pw.Document doc,
    required String title,
    required String? relativePath,
    required bool rasterizePdf,
  }) async {
    final file = await _fileStorage.resolveFile(relativePath);
    if (file == null || !await file.exists()) return;

    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return;

    if (FileStorageService.isPdfPath(file.path)) {
      if (rasterizePdf) {
        try {
          int pageIndex = 1;
          await for (final rasterPage in Printing.raster(bytes, dpi: 130)) {
            final pngBytes = await rasterPage.toPng();
            _addImagePage(doc, '$title (Page $pageIndex)', pngBytes);
            pageIndex++;
          }
          return;
        } catch (_) {
          // Graceful fallback if platform PDF rasterizer is unavailable
        }
      }
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                title,
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 12),
              pw.Text(
                'Attached PDF file stored in vault: ${p.basename(file.path)} '
                '(${(bytes.length / 1024).toStringAsFixed(1)} KB).',
              ),
            ],
          ),
        ),
      );
      return;
    }

    // Standard image attachment (PNG / JPG / JPEG)
    try {
      _addImagePage(doc, title, bytes);
    } catch (_) {
      // Ignore corrupt image bytes rather than failing Claim Kit generation
    }
  }

  void _addImagePage(pw.Document doc, String title, Uint8List imageBytes) {
    final image = pw.MemoryImage(imageBytes);
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromHex('#0F766E'),
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Expanded(
              child: pw.Center(
                child: pw.Container(
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColor.fromHex('#CBD5E1')),
                  ),
                  child: pw.Image(image, fit: pw.BoxFit.contain),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _pdfSafe(String text) {
    return text
        .replaceAll('₹', 'Rs. ')
        .replaceAll('•', '-')
        .replaceAll('·', '|')
        .replaceAll('—', '-');
  }

  pw.TableRow _specRow(String label, String value) {
    return pw.TableRow(
      children: [
        pw.Container(
          color: PdfColor.fromHex('#F8FAFC'),
          padding: const pw.EdgeInsets.all(7),
          child: pw.Text(
            _pdfSafe(label),
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
              color: PdfColor.fromHex('#334155'),
            ),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.all(7),
          child: pw.Text(
            _pdfSafe(value),
            style: const pw.TextStyle(fontSize: 10),
          ),
        ),
      ],
    );
  }

  pw.Widget _cell(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text.isEmpty ? '-' : _pdfSafe(text),
        style: const pw.TextStyle(fontSize: 9),
      ),
    );
  }
}
