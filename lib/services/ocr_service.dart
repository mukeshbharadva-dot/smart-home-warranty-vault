import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../models/ocr_result.dart';

/// Pure-Dart receipt text parser used by [OcrService] and unit tests.
/// Extracts Purchase Date, Total Amount, and Serial/IMEI from Indian &
/// international retail invoices.
class ReceiptParser {
  ReceiptParser._();

  static const Map<String, int> _monthLookup = {
    'jan': 1,
    'january': 1,
    'feb': 2,
    'february': 2,
    'mar': 3,
    'march': 3,
    'apr': 4,
    'april': 4,
    'may': 5,
    'jun': 6,
    'june': 6,
    'jul': 7,
    'july': 7,
    'aug': 8,
    'august': 8,
    'sep': 9,
    'sept': 9,
    'september': 9,
    'oct': 10,
    'october': 10,
    'nov': 11,
    'november': 11,
    'dec': 12,
    'december': 12,
  };

  static OcrExtractionResult parse(String rawText) {
    final normalized = rawText.replaceAll('\r\n', '\n');
    final lines = normalized
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final date = _extractDate(lines, normalized);
    final amount = _extractTotalAmount(lines);
    final serial = _extractSerialOrImei(lines, normalized);

    final matched = <String>[];
    if (date != null) matched.add('Purchase Date');
    if (amount != null) matched.add('Total Amount');
    if (serial != null) matched.add('Serial / IMEI');

    return OcrExtractionResult(
      purchaseDate: date,
      totalAmount: amount,
      serialOrImei: serial,
      rawText: rawText,
      matchedFields: matched,
    );
  }

  static DateTime? _extractDate(List<String> lines, String fullText) {
    final labeledLines = lines.where(
      (line) => RegExp(
        r'\b(invoice\s*date|bill\s*date|purchase\s*date|order\s*date|dated|date)\b',
        caseSensitive: false,
      ).hasMatch(line),
    );

    for (final line in labeledLines) {
      final parsed = _parseFirstDateInText(line);
      if (parsed != null) return parsed;
    }

    return _parseFirstDateInText(fullText);
  }

  static DateTime? _parseFirstDateInText(String text) {
    // 1) YYYY-MM-DD or YYYY/MM/DD
    final isoMatch = RegExp(r'\b((?:19|20)\d{2})[-/.](\d{1,2})[-/.](\d{1,2})\b')
        .firstMatch(text);
    if (isoMatch != null) {
      final dt = _tryBuildDate(
        int.parse(isoMatch.group(1)!),
        int.parse(isoMatch.group(2)!),
        int.parse(isoMatch.group(3)!),
      );
      if (dt != null) return dt;
    }

    // 2) DD/MM/YYYY, DD-MM-YYYY, DD.MM.YY (Indian invoice standard)
    final dmyMatch = RegExp(r'\b(\d{1,2})[-/.](\d{1,2})[-/.](\d{2,4})\b')
        .firstMatch(text);
    if (dmyMatch != null) {
      final first = int.parse(dmyMatch.group(1)!);
      final second = int.parse(dmyMatch.group(2)!);
      var year = int.parse(dmyMatch.group(3)!);
      if (year < 100) year += 2000;

      // Prefer DD/MM/YYYY unless second > 12 (MM/DD/YYYY fallback)
      DateTime? dt;
      if (second <= 12) {
        dt = _tryBuildDate(year, second, first);
      } else if (first <= 12) {
        dt = _tryBuildDate(year, first, second);
      }
      if (dt != null) return dt;
    }

    // 3) DD MMM YYYY or DD-MMM-YYYY (e.g. 14 Aug 2025)
    final dayMonYear = RegExp(
      r'\b(\d{1,2})[\s\-,]+([A-Za-z]{3,9})[\s\-,]+((?:19|20)\d{2})\b',
    ).firstMatch(text);
    if (dayMonYear != null) {
      final month = _monthLookup[dayMonYear.group(2)!.toLowerCase()];
      if (month != null) {
        final dt = _tryBuildDate(
          int.parse(dayMonYear.group(3)!),
          month,
          int.parse(dayMonYear.group(1)!),
        );
        if (dt != null) return dt;
      }
    }

    // 4) MMM DD, YYYY (e.g. Aug 14, 2025)
    final monDayYear = RegExp(
      r'\b([A-Za-z]{3,9})[\s\-]+(\d{1,2})(?:st|nd|rd|th)?[\s,]+((?:19|20)\d{2})\b',
    ).firstMatch(text);
    if (monDayYear != null) {
      final month = _monthLookup[monDayYear.group(1)!.toLowerCase()];
      if (month != null) {
        final dt = _tryBuildDate(
          int.parse(monDayYear.group(3)!),
          month,
          int.parse(monDayYear.group(2)!),
        );
        if (dt != null) return dt;
      }
    }

    return null;
  }

  static DateTime? _tryBuildDate(int year, int month, int day) {
    final maxYear = DateTime.now().year + 1;
    if (year < 1995 || year > maxYear) return null;
    if (month < 1 || month > 12) return null;
    if (day < 1 || day > 31) return null;
    final candidate = DateTime(year, month, day);
    if (candidate.year != year ||
        candidate.month != month ||
        candidate.day != day) {
      return null;
    }
    return candidate;
  }

  static double? _extractTotalAmount(List<String> lines) {
    final strongTotalRegex = RegExp(
      r'\b(grand\s*total|net\s*payable|total\s*payable|amount\s*payable|invoice\s*(?:total|value|amount)|total\s*amount|final\s*amount|bill\s*total)\b',
      caseSensitive: false,
    );
    final genericTotalRegex = RegExp(
      r'\b(total|net\s*amt|payable)\b',
      caseSensitive: false,
    );
    final excludeRegex = RegExp(
      r'\b(sub\s*total|gst|cgst|sgst|igst|tax|discount|qty|quantity|pin|phone|mobile|imei|serial)\b',
      caseSensitive: false,
    );

    // Pass 1: Strong total keyword on same line or immediately following line
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (strongTotalRegex.hasMatch(line)) {
        final onLine = _largestCurrencyNumber(line);
        if (onLine != null) return onLine;
        if (i + 1 < lines.length) {
          final nextLineVal = _largestCurrencyNumber(lines[i + 1]);
          if (nextLineVal != null) return nextLineVal;
        }
      }
    }

    // Pass 2: Generic "Total" lines (prefer bottom-most non-tax total)
    double? genericCandidate;
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (genericTotalRegex.hasMatch(line) && !excludeRegex.hasMatch(line)) {
        final onLine = _largestCurrencyNumber(line);
        if (onLine != null) {
          genericCandidate = onLine;
        } else if (i + 1 < lines.length) {
          final nextVal = _largestCurrencyNumber(lines[i + 1]);
          if (nextVal != null) genericCandidate = nextVal;
        }
      }
    }
    if (genericCandidate != null) return genericCandidate;

    // Pass 3: Largest explicitly currency-prefixed value (₹ / Rs. / INR / $)
    double? maxPrefixed;
    final prefixedRegex = RegExp(
      r'(?:₹|Rs\.?|INR|\$|€|£)\s*([0-9][0-9,]*(?:\.\d{1,2})?)',
      caseSensitive: false,
    );
    for (final line in lines) {
      for (final match in prefixedRegex.allMatches(line)) {
        final value = _parseAmountToken(match.group(1)!);
        if (value != null &&
            value >= 50 &&
            value <= 50000000 &&
            (maxPrefixed == null || value > maxPrefixed)) {
          maxPrefixed = value;
        }
      }
    }
    return maxPrefixed;
  }

  static double? _largestCurrencyNumber(String line) {
    final matches = RegExp(
      r'(?:₹|Rs\.?|INR|\$|€|£)?\s*([0-9]{1,3}(?:,[0-9]{2,3})+(?:\.\d{1,2})?|[0-9]{3,8}(?:\.\d{1,2})?)(?:/-)?',
      caseSensitive: false,
    ).allMatches(line);

    double? best;
    for (final m in matches) {
      final raw = m.group(1);
      if (raw == null) continue;
      // Skip 4-digit years like 2025 when unformatted without decimals or commas
      if (!raw.contains(',') &&
          !raw.contains('.') &&
          raw.length == 4 &&
          (raw.startsWith('19') || raw.startsWith('20'))) {
        continue;
      }
      final val = _parseAmountToken(raw);
      if (val != null && val >= 50 && val <= 50000000) {
        if (best == null || val > best) best = val;
      }
    }
    return best;
  }

  static double? _parseAmountToken(String raw) {
    final cleaned = raw.replaceAll(',', '').trim();
    return double.tryParse(cleaned);
  }

  static String? _extractSerialOrImei(List<String> lines, String fullText) {
    // Pass 1: Explicit labeled Serial / IMEI lines
    final labelRegex = RegExp(
      r'(?:IMEI(?:\s*1|\s*No\.?|/MEID)?|Serial\s*(?:No\.?|Number|#)|S/N|Sr\.?\s*No\.?|Machine\s*No\.?)\s*[:#\-]?\s*([A-Z0-9][A-Z0-9\-/]{5,23})',
      caseSensitive: false,
    );

    for (final line in lines) {
      final match = labelRegex.firstMatch(line);
      if (match != null) {
        final token = match.group(1)!.trim();
        if (_looksLikeValidSerial(token)) {
          return token.toUpperCase();
        }
      }
    }

    // Pass 2: Standalone 15-digit IMEI fallback
    final imeiMatch = RegExp(r'\b(\d{15})\b').firstMatch(fullText);
    if (imeiMatch != null) {
      return imeiMatch.group(1);
    }

    return null;
  }

  static bool _looksLikeValidSerial(String token) {
    if (token.length < 6 || token.length > 24) return false;
    final upper = token.toUpperCase();
    // Avoid capturing words like "NUMBER" or pure alphabetic text
    if (!RegExp(r'\d').hasMatch(upper)) return false;
    if (upper == 'NUMBER' || upper == 'INVOICE') return false;
    return true;
  }
}

/// On-device Google ML Kit text recognition wrapper for offline receipt OCR.
class OcrService {
  Future<OcrExtractionResult> scanReceiptImage(String imagePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final recognized = await recognizer.processImage(inputImage);
      return ReceiptParser.parse(recognized.text);
    } finally {
      await recognizer.close();
    }
  }
}
