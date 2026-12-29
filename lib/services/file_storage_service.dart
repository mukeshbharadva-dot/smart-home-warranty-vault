import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Manages offline bill, warranty card, and AMC document files inside
/// `<appDocDir>/vault_files/<applianceId>/...` using portable relative paths
/// so ZIP vault backups restore seamlessly across devices.
class FileStorageService {
  FileStorageService({Directory? baseDirectoryOverride})
    : _baseDirectoryOverride = baseDirectoryOverride;

  static const String vaultFolderName = 'vault_files';
  final Directory? _baseDirectoryOverride;

  Future<Directory> getBaseDirectory() async {
    if (_baseDirectoryOverride != null) {
      return _baseDirectoryOverride;
    }
    return getApplicationDocumentsDirectory();
  }

  Future<Directory> getVaultDirectory() async {
    final base = await getBaseDirectory();
    final vaultDir = Directory(p.join(base.path, vaultFolderName));
    if (!await vaultDir.exists()) {
      await vaultDir.create(recursive: true);
    }
    return vaultDir;
  }

  /// Copies a picked image or PDF into the appliance's private vault folder
  /// and returns its portable relative path (`<applianceId>/<filename>`).
  Future<String> saveAttachment({
    required String sourcePath,
    required String applianceId,
    required String prefix,
  }) async {
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw FileSystemException('Selected file no longer exists', sourcePath);
    }

    final vaultDir = await getVaultDirectory();
    final itemDir = Directory(p.join(vaultDir.path, applianceId));
    if (!await itemDir.exists()) {
      await itemDir.create(recursive: true);
    }

    final ext = p.extension(sourcePath).toLowerCase();
    final safeExt = ext.isEmpty ? '.jpg' : ext;
    final fileName =
        '${prefix}_${DateTime.now().millisecondsSinceEpoch}$safeExt';
    final destPath = p.join(itemDir.path, fileName);

    await sourceFile.copy(destPath);
    return p.posix.join(applianceId, fileName);
  }

  /// Resolves a stored relative path into an absolute [File], or null if unset.
  Future<File?> resolveFile(String? relativePath) async {
    if (relativePath == null || relativePath.trim().isEmpty) return null;
    final normalized = relativePath.replaceAll('\\', '/');
    if (p.isAbsolute(normalized)) {
      return File(normalized);
    }
    final vaultDir = await getVaultDirectory();
    final segments = normalized.split('/').where((s) => s.isNotEmpty).toList();
    return File(p.joinAll([vaultDir.path, ...segments]));
  }

  Future<void> deleteFileIfExists(String? relativePath) async {
    final file = await resolveFile(relativePath);
    if (file != null && await file.exists()) {
      await file.delete();
    }
  }

  Future<void> deleteApplianceFolder(String applianceId) async {
    final vaultDir = await getVaultDirectory();
    final itemDir = Directory(p.join(vaultDir.path, applianceId));
    if (await itemDir.exists()) {
      await itemDir.delete(recursive: true);
    }
  }

  static bool isPdfPath(String? filePath) {
    if (filePath == null) return false;
    return p.extension(filePath).toLowerCase() == '.pdf';
  }

  /// Generates a realistic offline sample PDF (invoice, warranty card, or AMC)
  /// for pre-loaded sample appliances so document viewer & claim kit work
  /// immediately on first launch.
  Future<String> writeSamplePdfDocument({
    required String applianceId,
    required String fileName,
    required String documentTitle,
    required String vendorName,
    required String productName,
    required String brandModel,
    required String serialOrImei,
    required String dateLabel,
    required String amountLabel,
    required List<String> bulletLines,
  }) async {
    final vaultDir = await getVaultDirectory();
    final itemDir = Directory(p.join(vaultDir.path, applianceId));
    if (!await itemDir.exists()) {
      await itemDir.create(recursive: true);
    }

    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                width: double.infinity,
                padding: const pw.EdgeInsets.all(18),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#0F766E'),
                  borderRadius: pw.BorderRadius.circular(8),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      _pdfSafe(documentTitle.toUpperCase()),
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      _pdfSafe(vendorName),
                      style: const pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),
              pw.Container(
                padding: const pw.EdgeInsets.all(14),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColor.fromHex('#CBD5E1')),
                  borderRadius: pw.BorderRadius.circular(6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _pdfKeyVal('Product', productName),
                    _pdfKeyVal('Brand & Model', brandModel),
                    _pdfKeyVal('Serial / IMEI', serialOrImei),
                    _pdfKeyVal('Date', dateLabel),
                    _pdfKeyVal('Total Amount', amountLabel),
                  ],
                ),
              ),
              pw.SizedBox(height: 20),
              pw.Text(
                'Coverage & Verification Notes',
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColor.fromHex('#0F172A'),
                ),
              ),
              pw.SizedBox(height: 8),
              ...bulletLines.map(
                (line) => pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 6),
                  child: pw.Row(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('-  ', style: const pw.TextStyle(fontSize: 11)),
                      pw.Expanded(
                        child: pw.Text(
                          _pdfSafe(line),
                          style: const pw.TextStyle(fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              pw.Spacer(),
              pw.Divider(color: PdfColor.fromHex('#CBD5E1')),
              pw.Text(
                'Sample offline document bundled with Smart Home & Warranty Vault Pro.',
                style: pw.TextStyle(
                  fontSize: 9,
                  color: PdfColor.fromHex('#64748B'),
                ),
              ),
            ],
          );
        },
      ),
    );

    final bytes = await doc.save();
    final destFile = File(p.join(itemDir.path, fileName));
    await destFile.writeAsBytes(bytes, flush: true);
    return p.posix.join(applianceId, fileName);
  }

  /// Writes a crisp, lightweight stylized PNG invoice thumbnail so pre-loaded
  /// sample cards display real local raster images on the dashboard and inside
  /// the zoomable image viewer without needing external asset files.
  Future<String> writeSampleBillPng({
    required String applianceId,
    required String fileName,
    required int accentRgb,
  }) async {
    final vaultDir = await getVaultDirectory();
    final itemDir = Directory(p.join(vaultDir.path, applianceId));
    if (!await itemDir.exists()) {
      await itemDir.create(recursive: true);
    }

    final pngBytes = _buildStylizedReceiptPng(accentRgb: accentRgb);
    final destFile = File(p.join(itemDir.path, fileName));
    await destFile.writeAsBytes(pngBytes, flush: true);
    return p.posix.join(applianceId, fileName);
  }

  static String _pdfSafe(String text) {
    return text
        .replaceAll('₹', 'Rs. ')
        .replaceAll('•', '-')
        .replaceAll('·', '|')
        .replaceAll('—', '-');
  }

  pw.Widget _pdfKeyVal(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.SizedBox(
            width: 120,
            child: pw.Text(
              _pdfSafe(label),
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 11,
                color: PdfColor.fromHex('#475569'),
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              _pdfSafe(value),
              style: const pw.TextStyle(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  /// Generates a clean 240x320 RGB PNG depicting a stylized receipt card with
  /// header bar, horizontal line items, and verified seal using standard zlib.
  static Uint8List _buildStylizedReceiptPng({required int accentRgb}) {
    const width = 240;
    const height = 320;
    final ar = (accentRgb >> 16) & 0xFF;
    final ag = (accentRgb >> 8) & 0xFF;
    final ab = accentRgb & 0xFF;

    final raw = BytesBuilder();
    for (int y = 0; y < height; y++) {
      raw.addByte(0); // PNG filter type 0 (None)
      for (int x = 0; x < width; x++) {
        int r = 248, g = 250, b = 252; // Crisp slate-white paper

        // Outer border
        if (x < 4 || x >= width - 4 || y < 4 || y >= height - 4) {
          r = 226;
          g = 232;
          b = 240;
        }
        // Colored invoice header banner
        else if (y >= 12 && y < 66 && x >= 12 && x < width - 12) {
          r = ar;
          g = ag;
          b = ab;
          // Simulated white title bars inside banner
          if ((y >= 26 && y < 34 && x >= 24 && x < 150) ||
              (y >= 42 && y < 48 && x >= 24 && x < 110)) {
            r = 255;
            g = 255;
            b = 255;
          }
        }
        // Simulated receipt detail rows
        else if (x >= 20 && x < width - 20) {
          final isRowBar =
              (y >= 88 && y < 96 && x < 170) ||
              (y >= 108 && y < 114 && x < 210) ||
              (y >= 126 && y < 132 && x < 185) ||
              (y >= 152 && y < 158 && x < 215) ||
              (y >= 170 && y < 176 && x < 160) ||
              (y >= 188 && y < 194 && x < 195) ||
              (y >= 216 && y < 224 && x < 140);
          final isDivider = (y == 142 || y == 206 || y == 254);
          final isTotalBox = y >= 264 && y < 296 && x >= 20 && x < width - 20;

          if (isRowBar) {
            r = 148;
            g = 163;
            b = 184;
          } else if (isDivider) {
            r = 203;
            g = 213;
            b = 225;
          } else if (isTotalBox) {
            r = 240;
            g = 253;
            b = 250;
            if (y >= 276 && y < 284 && x >= 32 && x < 115) {
              r = ar;
              g = ag;
              b = ab;
            } else if (y >= 276 && y < 284 && x >= 155 && x < 208) {
              r = 15;
              g = 23;
              b = 42;
            }
          }
        }

        raw.addByte(r);
        raw.addByte(g);
        raw.addByte(b);
      }
    }

    final compressed = zlib.encode(raw.takeBytes());
    final out = BytesBuilder();
    // PNG signature
    out.add(const [137, 80, 78, 71, 13, 10, 26, 10]);

    // IHDR chunk
    final ihdr = ByteData(13)
      ..setUint32(0, width)
      ..setUint32(4, height)
      ..setUint8(8, 8) // bit depth
      ..setUint8(9, 2) // RGB
      ..setUint8(10, 0)
      ..setUint8(11, 0)
      ..setUint8(12, 0);
    _writePngChunk(out, 'IHDR', ihdr.buffer.asUint8List());
    _writePngChunk(out, 'IDAT', Uint8List.fromList(compressed));
    _writePngChunk(out, 'IEND', Uint8List(0));
    return out.takeBytes();
  }

  static void _writePngChunk(BytesBuilder out, String type, Uint8List data) {
    final lenBytes = ByteData(4)..setUint32(0, data.length);
    out.add(lenBytes.buffer.asUint8List());
    final typeBytes = Uint8List.fromList(type.codeUnits);
    out.add(typeBytes);
    out.add(data);

    final crcInput = Uint8List(typeBytes.length + data.length)
      ..setRange(0, typeBytes.length, typeBytes)
      ..setRange(typeBytes.length, typeBytes.length + data.length, data);
    final crc = _crc32(crcInput);
    final crcBytes = ByteData(4)..setUint32(0, crc);
    out.add(crcBytes.buffer.asUint8List());
  }

  static int _crc32(Uint8List bytes) {
    int crc = 0xFFFFFFFF;
    for (final byte in bytes) {
      crc ^= byte;
      for (int i = 0; i < 8; i++) {
        if ((crc & 1) != 0) {
          crc = (crc >>> 1) ^ 0xEDB88320;
        } else {
          crc = crc >>> 1;
        }
      }
    }
    return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }
}
