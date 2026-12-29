class OcrExtractionResult {
  const OcrExtractionResult({
    this.purchaseDate,
    this.totalAmount,
    this.serialOrImei,
    this.rawText = '',
    this.matchedFields = const [],
  });

  final DateTime? purchaseDate;
  final double? totalAmount;
  final String? serialOrImei;
  final String rawText;
  final List<String> matchedFields;

  bool get hasAnyExtraction =>
      purchaseDate != null || totalAmount != null || serialOrImei != null;
}
