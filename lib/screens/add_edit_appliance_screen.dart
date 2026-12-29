import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../models/appliance.dart';
import '../models/appliance_bundle.dart';
import '../models/extended_warranty.dart';
import '../providers/vault_provider.dart';
import '../services/permission_service.dart';
import '../utils/formatters.dart';
import '../widgets/document_attachment_tile.dart';

class AddEditApplianceScreen extends StatefulWidget {
  const AddEditApplianceScreen({super.key, this.existingBundle});

  final ApplianceBundle? existingBundle;

  @override
  State<AddEditApplianceScreen> createState() => _AddEditApplianceScreenState();
}

class _AddEditApplianceScreenState extends State<AddEditApplianceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _uuid = const Uuid();
  final _imagePicker = ImagePicker();

  late final String _applianceId;

  // Core field controllers
  final _nameCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  final _serialCtrl = TextEditingController();
  final _roomCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _storeCtrl = TextEditingController();
  final _warrantyMonthsCtrl = TextEditingController();
  final _carePhoneCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  // Extended Warranty / AMC controllers
  final _amcProviderCtrl = TextEditingController();
  final _amcCostCtrl = TextEditingController();
  final _amcNotesCtrl = TextEditingController();

  ApplianceCategory _category = ApplianceCategory.appliances;
  DateTime _purchaseDate = AppFormatters.dateOnly(DateTime.now());
  String? _billFilePath;
  String? _warrantyCardPath;

  bool _amcEnabled = false;
  DateTime _amcExpiryDate = AppFormatters.addMonths(
    AppFormatters.dateOnly(DateTime.now()),
    24,
  );
  String? _amcFilePath;

  bool _serviceReminderEnabled = false;
  int _serviceIntervalMonths = 6;
  DateTime _nextServiceDate = AppFormatters.addMonths(
    AppFormatters.dateOnly(DateTime.now()),
    6,
  );

  bool _scanningOcr = false;
  bool _saving = false;
  List<String> _ocrExtractedSummary = [];

  static const List<String> _suggestedRooms = [
    'Living Room',
    'Kitchen',
    'Master Bedroom',
    'Utility Area',
    'Home Office',
    'Personal',
    'Garage',
  ];

  bool get _isEditing => widget.existingBundle != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingBundle;
    if (existing != null) {
      final a = existing.appliance;
      _applianceId = a.id;
      _nameCtrl.text = a.productName;
      _brandCtrl.text = a.brand;
      _modelCtrl.text = a.model;
      _serialCtrl.text = a.serialOrImei;
      _roomCtrl.text = a.roomOrOwner;
      _category = a.category;
      _purchaseDate = AppFormatters.dateOnly(a.purchaseDate);
      _priceCtrl.text = a.price > 0 ? a.price.toStringAsFixed(0) : '';
      _storeCtrl.text = a.storeName;
      _warrantyMonthsCtrl.text = a.warrantyMonths.toString();
      _carePhoneCtrl.text = a.customerCarePhone;
      _notesCtrl.text = a.notes;
      _billFilePath = a.billFilePath;
      _warrantyCardPath = a.warrantyCardPath;
      _serviceReminderEnabled = a.serviceReminderEnabled;
      _serviceIntervalMonths = a.serviceIntervalMonths;
      _nextServiceDate =
          a.nextServiceDate ??
          AppFormatters.addMonths(_purchaseDate, a.serviceIntervalMonths);

      final amc = existing.extendedWarranty;
      if (amc != null) {
        _amcEnabled = true;
        _amcProviderCtrl.text = amc.planProvider;
        _amcExpiryDate = AppFormatters.dateOnly(amc.expiryDate);
        _amcCostCtrl.text = amc.planCost > 0
            ? amc.planCost.toStringAsFixed(0)
            : '';
        _amcFilePath = amc.amcFilePath;
        _amcNotesCtrl.text = amc.notes;
      }
    } else {
      _applianceId = _uuid.v4();
      _roomCtrl.text = 'Living Room';
      _warrantyMonthsCtrl.text = '12';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _brandCtrl.dispose();
    _modelCtrl.dispose();
    _serialCtrl.dispose();
    _roomCtrl.dispose();
    _priceCtrl.dispose();
    _storeCtrl.dispose();
    _warrantyMonthsCtrl.dispose();
    _carePhoneCtrl.dispose();
    _notesCtrl.dispose();
    _amcProviderCtrl.dispose();
    _amcCostCtrl.dispose();
    _amcNotesCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanBillWithOcr(ImageSource source) async {
    final permitted = source == ImageSource.camera
        ? await PermissionService.ensureCameraPermission(context)
        : await PermissionService.ensurePhotosOrStoragePermission(context);
    if (!permitted || !mounted) return;

    final picked = await _imagePicker.pickImage(
      source: source,
      imageQuality: 90,
      maxWidth: 2200,
    );
    if (picked == null || !mounted) return;

    setState(() {
      _scanningOcr = true;
      _ocrExtractedSummary = [];
    });

    try {
      final vault = context.read<VaultProvider>();
      final savedBillPath = await vault.fileStorageService.saveAttachment(
        sourcePath: picked.path,
        applianceId: _applianceId,
        prefix: 'bill',
      );
      final ocrResult = await vault.ocrService.scanReceiptImage(picked.path);

      if (!mounted) return;
      setState(() {
        _billFilePath = savedBillPath;
        if (ocrResult.purchaseDate != null) {
          _purchaseDate = ocrResult.purchaseDate!;
        }
        if (ocrResult.totalAmount != null) {
          _priceCtrl.text = ocrResult.totalAmount!.toStringAsFixed(
            ocrResult.totalAmount! % 1 == 0 ? 0 : 2,
          );
        }
        if (ocrResult.serialOrImei != null) {
          _serialCtrl.text = ocrResult.serialOrImei!;
        }
        _ocrExtractedSummary = ocrResult.matchedFields;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ocrResult.hasAnyExtraction
                ? 'Auto-filled: ${ocrResult.matchedFields.join(', ')} & attached bill.'
                : 'Bill attached. No date/price/serial auto-detected — please fill manually.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('OCR scan failed: $e')));
    } finally {
      if (mounted) setState(() => _scanningOcr = false);
    }
  }

  Future<void> _pickAttachment({
    required String prefix,
    required void Function(String path) onSaved,
    required _PickMode mode,
  }) async {
    String? rawPath;
    if (mode == _PickMode.camera) {
      if (!await PermissionService.ensureCameraPermission(context)) return;
      final img = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 88,
        maxWidth: 2200,
      );
      rawPath = img?.path;
    } else if (mode == _PickMode.gallery) {
      if (!await PermissionService.ensurePhotosOrStoragePermission(context)) {
        return;
      }
      final img = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: 2200,
      );
      rawPath = img?.path;
    } else {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'],
      );
      rawPath = result?.files.single.path;
    }

    if (rawPath == null || !mounted) return;
    final vault = context.read<VaultProvider>();
    final saved = await vault.fileStorageService.saveAttachment(
      sourcePath: rawPath,
      applianceId: _applianceId,
      prefix: prefix,
    );
    if (!mounted) return;
    setState(() => onSaved(saved));
  }

  Future<void> _pickDate({
    required DateTime initial,
    required ValueChanged<DateTime> onPicked,
    DateTime? firstDate,
    DateTime? lastDate,
  }) async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate ?? DateTime(2000),
      lastDate: lastDate ?? DateTime(2050),
    );
    if (chosen != null) {
      setState(() => onPicked(AppFormatters.dateOnly(chosen)));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final now = DateTime.now();
      final warrantyMonths =
          int.tryParse(_warrantyMonthsCtrl.text.trim()) ?? 12;
      final price =
          double.tryParse(_priceCtrl.text.replaceAll(',', '').trim()) ?? 0;

      final appliance = Appliance(
        id: _applianceId,
        productName: _nameCtrl.text.trim(),
        brand: _brandCtrl.text.trim(),
        model: _modelCtrl.text.trim(),
        serialOrImei: _serialCtrl.text.trim(),
        roomOrOwner: _roomCtrl.text.trim().isEmpty
            ? 'Home'
            : _roomCtrl.text.trim(),
        category: _category,
        purchaseDate: _purchaseDate,
        price: price,
        storeName: _storeCtrl.text.trim(),
        warrantyMonths: warrantyMonths.clamp(0, 240),
        customerCarePhone: _carePhoneCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        billFilePath: _billFilePath,
        warrantyCardPath: _warrantyCardPath,
        serviceReminderEnabled: _serviceReminderEnabled,
        serviceIntervalMonths: _serviceIntervalMonths,
        nextServiceDate: _serviceReminderEnabled ? _nextServiceDate : null,
        createdAt: widget.existingBundle?.appliance.createdAt ?? now,
        updatedAt: now,
      );

      ExtendedWarranty? amc;
      if (_amcEnabled) {
        final amcCost =
            double.tryParse(_amcCostCtrl.text.replaceAll(',', '').trim()) ?? 0;
        amc = ExtendedWarranty(
          id: widget.existingBundle?.extendedWarranty?.id ?? _uuid.v4(),
          applianceId: _applianceId,
          planProvider: _amcProviderCtrl.text.trim().isEmpty
              ? 'Extended Warranty / AMC'
              : _amcProviderCtrl.text.trim(),
          expiryDate: _amcExpiryDate,
          planCost: amcCost,
          amcFilePath: _amcFilePath,
          notes: _amcNotesCtrl.text.trim(),
        );
      }

      final vault = context.read<VaultProvider>();
      await vault.saveAppliance(appliance: appliance, extendedWarranty: amc);

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not save appliance: $e')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final settings = context.watch<VaultProvider>().settings;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Appliance' : 'Add Appliance'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save'),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
          children: [
            // Smart OCR Scan Banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    scheme.primary,
                    scheme.primary.withValues(alpha: 0.82),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.document_scanner_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Scan Bill to Auto-Fill (Offline OCR)',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Extract Purchase Date, Total Amount, and Serial/IMEI on-device using Google ML Kit.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_scanningOcr)
                    const Row(
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Reading receipt offline...',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: () =>
                                _scanBillWithOcr(ImageSource.camera),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: scheme.primary,
                            ),
                            icon: const Icon(
                              Icons.camera_alt_rounded,
                              size: 18,
                            ),
                            label: const Text('Scan Camera'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _scanBillWithOcr(ImageSource.gallery),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white70),
                            ),
                            icon: const Icon(
                              Icons.photo_library_rounded,
                              size: 18,
                            ),
                            label: const Text('From Gallery'),
                          ),
                        ),
                      ],
                    ),
                  if (_ocrExtractedSummary.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: _ocrExtractedSummary
                          .map(
                            (field) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '✓ $field',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 20),
            const _SectionHeading(
              icon: Icons.devices_other_rounded,
              title: 'Core Appliance Details',
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Product Name *',
                hintText: 'e.g., LG 8kg Front Load Washing Machine',
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter product name' : null,
            ),
            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _brandCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Brand *',
                      hintText: 'e.g., LG, Daikin',
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _modelCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Model Number',
                      hintText: 'e.g., FHM1408BDL',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _serialCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Serial / IMEI Number',
                hintText: '15-digit IMEI or alphanumeric S/N',
                prefixIcon: Icon(Icons.qr_code_2_rounded),
              ),
            ),
            const SizedBox(height: 12),

            DropdownButtonFormField<ApplianceCategory>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: ApplianceCategory.values
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Row(
                        children: [
                          Icon(c.icon, size: 18),
                          const SizedBox(width: 10),
                          Text(c.label),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _category = val);
              },
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _roomCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Room / Owner Tag',
                hintText: 'e.g., Kitchen, Master Bedroom, Personal',
                prefixIcon: Icon(Icons.meeting_room_outlined),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _suggestedRooms
                  .map(
                    (room) => ActionChip(
                      label: Text(room, style: const TextStyle(fontSize: 12)),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(() => _roomCtrl.text = room),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),

            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => _pickDate(
                      initial: _purchaseDate,
                      onPicked: (d) => _purchaseDate = d,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Purchase Date',
                        suffixIcon: Icon(
                          Icons.calendar_today_rounded,
                          size: 18,
                        ),
                      ),
                      child: Text(AppFormatters.formatDate(_purchaseDate)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _priceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Price (${settings.currencySymbol})',
                      hintText: '36990',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _storeCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Store / Dealer Name',
                hintText: 'e.g., Croma, Amazon India, Reliance Digital',
              ),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _warrantyMonthsCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Standard Warranty Duration (Months)',
                hintText: '12',
              ),
              validator: (v) {
                final parsed = int.tryParse(v?.trim() ?? '');
                if (parsed == null || parsed < 0) return 'Enter valid months';
                return null;
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [6, 12, 24, 36, 60]
                  .map(
                    (m) => ActionChip(
                      label: Text(
                        m < 12 ? '${m}m' : '${m ~/ 12} yr${m > 12 ? 's' : ''}',
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () =>
                          setState(() => _warrantyMonthsCtrl.text = '$m'),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _carePhoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Customer Care Phone',
                hintText: '1800-XXX-XXXX',
                prefixIcon: Icon(Icons.support_agent_rounded),
              ),
            ),
            const SizedBox(height: 12),

            TextFormField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notes',
                hintText:
                    'Motor warranty terms, dealer invoice ID, accessories...',
              ),
            ),

            const SizedBox(height: 20),
            const _SectionHeading(
              icon: Icons.attach_file_rounded,
              title: 'Offline Bill & Warranty Documents',
            ),
            const SizedBox(height: 10),
            DocumentAttachmentTile(
              title: 'Standard Purchase Bill / Invoice',
              subtitle: 'Attach invoice photo or PDF',
              currentPath: _billFilePath,
              onPickCamera: () => _pickAttachment(
                prefix: 'bill',
                mode: _PickMode.camera,
                onSaved: (path) => _billFilePath = path,
              ),
              onPickGallery: () => _pickAttachment(
                prefix: 'bill',
                mode: _PickMode.gallery,
                onSaved: (path) => _billFilePath = path,
              ),
              onPickPdf: () => _pickAttachment(
                prefix: 'bill',
                mode: _PickMode.pdf,
                onSaved: (path) => _billFilePath = path,
              ),
              onClear: () => setState(() => _billFilePath = null),
            ),
            const SizedBox(height: 10),
            DocumentAttachmentTile(
              title: 'Warranty Card (Optional)',
              subtitle: 'Attach stamped warranty card or PDF',
              currentPath: _warrantyCardPath,
              onPickCamera: () => _pickAttachment(
                prefix: 'warranty',
                mode: _PickMode.camera,
                onSaved: (path) => _warrantyCardPath = path,
              ),
              onPickGallery: () => _pickAttachment(
                prefix: 'warranty',
                mode: _PickMode.gallery,
                onSaved: (path) => _warrantyCardPath = path,
              ),
              onPickPdf: () => _pickAttachment(
                prefix: 'warranty',
                mode: _PickMode.pdf,
                onSaved: (path) => _warrantyCardPath = path,
              ),
              onClear: () => setState(() => _warrantyCardPath = null),
            ),

            const SizedBox(height: 20),
            // Toggleable Extended Warranty / AMC Section
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Extended Warranty / AMC Plan',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Track Onsitego, Brand Care+, or Annual Maintenance contracts',
                      ),
                      value: _amcEnabled,
                      onChanged: (v) => setState(() => _amcEnabled = v),
                    ),
                    if (_amcEnabled) ...[
                      const Divider(),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _amcProviderCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Plan Provider *',
                          hintText: 'e.g., Onsitego, OneAssist, Brand AMC',
                        ),
                        validator: (v) =>
                            _amcEnabled && (v == null || v.trim().isEmpty)
                            ? 'Enter plan provider'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => _pickDate(
                                initial: _amcExpiryDate,
                                onPicked: (d) => _amcExpiryDate = d,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              child: InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'AMC / Extended Expiry',
                                  suffixIcon: Icon(
                                    Icons.calendar_today_rounded,
                                    size: 18,
                                  ),
                                ),
                                child: Text(
                                  AppFormatters.formatDate(_amcExpiryDate),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: _amcCostCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText:
                                    'Plan Cost (${settings.currencySymbol})',
                                hintText: '4499',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _amcNotesCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Policy ID / Coverage Notes',
                          hintText: 'Policy #OSG-8849201',
                        ),
                      ),
                      const SizedBox(height: 12),
                      DocumentAttachmentTile(
                        title: 'Extended Warranty / AMC Document',
                        subtitle: 'Attach separate AMC policy PDF or image',
                        currentPath: _amcFilePath,
                        onPickCamera: () => _pickAttachment(
                          prefix: 'amc',
                          mode: _PickMode.camera,
                          onSaved: (path) => _amcFilePath = path,
                        ),
                        onPickGallery: () => _pickAttachment(
                          prefix: 'amc',
                          mode: _PickMode.gallery,
                          onSaved: (path) => _amcFilePath = path,
                        ),
                        onPickPdf: () => _pickAttachment(
                          prefix: 'amc',
                          mode: _PickMode.pdf,
                          onSaved: (path) => _amcFilePath = path,
                        ),
                        onClear: () => setState(() => _amcFilePath = null),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),
            // Toggleable Periodic Service Reminder Section
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Periodic Service Reminder',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Auto-remind for RO filter change, AC jet wash, or drum clean',
                      ),
                      value: _serviceReminderEnabled,
                      onChanged: (v) =>
                          setState(() => _serviceReminderEnabled = v),
                    ),
                    if (_serviceReminderEnabled) ...[
                      const Divider(),
                      const SizedBox(height: 8),
                      Text(
                        'Service Frequency',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: [3, 6, 12]
                            .map(
                              (months) => ChoiceChip(
                                label: Text('Every $months months'),
                                selected: _serviceIntervalMonths == months,
                                onSelected: (_) {
                                  setState(() {
                                    _serviceIntervalMonths = months;
                                    _nextServiceDate = AppFormatters.addMonths(
                                      AppFormatters.dateOnly(DateTime.now()),
                                      months,
                                    );
                                  });
                                },
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: () => _pickDate(
                          initial: _nextServiceDate,
                          onPicked: (d) => _nextServiceDate = d,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Next Service Due Date',
                            suffixIcon: Icon(
                              Icons.event_repeat_rounded,
                              size: 18,
                            ),
                          ),
                          child: Text(
                            AppFormatters.formatDate(_nextServiceDate),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_circle_outline_rounded),
                label: Text(
                  _isEditing ? 'Update Appliance' : 'Save to Warranty Vault',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _PickMode { camera, gallery, pdf }

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 19, color: scheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}
