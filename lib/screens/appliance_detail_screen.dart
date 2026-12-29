import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../models/appliance_bundle.dart';
import '../models/service_log.dart';
import '../providers/vault_provider.dart';
import '../services/file_storage_service.dart';
import '../utils/formatters.dart';
import '../widgets/service_log_timeline.dart';
import '../widgets/status_pill.dart';
import 'add_edit_appliance_screen.dart';
import 'document_viewer_screen.dart';

class ApplianceDetailScreen extends StatefulWidget {
  const ApplianceDetailScreen({super.key, required this.applianceId});

  final String applianceId;

  @override
  State<ApplianceDetailScreen> createState() => _ApplianceDetailScreenState();
}

class _ApplianceDetailScreenState extends State<ApplianceDetailScreen> {
  bool _generatingClaimKit = false;

  Future<void> _copySerial(String serial) async {
    if (serial.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No Serial/IMEI saved for this item.')),
      );
      return;
    }
    await Clipboard.setData(ClipboardData(text: serial.trim()));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Copied Serial/IMEI: $serial')));
  }

  Future<void> _dialPhone(String rawPhone) async {
    final cleaned = AppFormatters.sanitizePhone(rawPhone);
    if (cleaned.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No phone number saved.')));
      return;
    }
    final uri = Uri(scheme: 'tel', path: cleaned);
    final launched = await launchUrl(uri);
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to open dialer for $rawPhone')),
      );
    }
  }

  Future<void> _generateAndShareClaimKit(ApplianceBundle bundle) async {
    if (_generatingClaimKit) return;
    setState(() => _generatingClaimKit = true);
    try {
      final vault = context.read<VaultProvider>();
      await vault.claimKitPdfService.generateAndShareClaimKit(
        bundle: bundle,
        settings: vault.settings,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not generate Claim Kit PDF: $e')),
      );
    } finally {
      if (mounted) setState(() => _generatingClaimKit = false);
    }
  }

  void _openDocuments(ApplianceBundle bundle, {int initialIndex = 0}) {
    final docs = _collectDocuments(bundle);
    if (docs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No bills or certificates attached yet. Tap Edit to attach.',
          ),
        ),
      );
      return;
    }
    final vault = context.read<VaultProvider>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DocumentViewerScreen(
          title: bundle.appliance.productName,
          documents: docs,
          fileStorage: vault.fileStorageService,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  List<VaultDocumentTab> _collectDocuments(ApplianceBundle bundle) {
    final docs = <VaultDocumentTab>[];
    if (bundle.appliance.billFilePath != null &&
        bundle.appliance.billFilePath!.isNotEmpty) {
      docs.add(
        VaultDocumentTab(
          label: 'Standard Bill',
          relativePath: bundle.appliance.billFilePath!,
        ),
      );
    }
    if (bundle.appliance.warrantyCardPath != null &&
        bundle.appliance.warrantyCardPath!.isNotEmpty) {
      docs.add(
        VaultDocumentTab(
          label: 'Warranty Card',
          relativePath: bundle.appliance.warrantyCardPath!,
        ),
      );
    }
    if (bundle.extendedWarranty?.amcFilePath != null &&
        bundle.extendedWarranty!.amcFilePath!.isNotEmpty) {
      docs.add(
        VaultDocumentTab(
          label: 'Extended AMC',
          relativePath: bundle.extendedWarranty!.amcFilePath!,
        ),
      );
    }
    return docs;
  }

  Future<void> _showAddServiceLogSheet(ApplianceBundle bundle) async {
    final issueCtrl = TextEditingController();
    final techNameCtrl = TextEditingController();
    final techPhoneCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    DateTime selectedDate = AppFormatters.dateOnly(DateTime.now());
    ServiceLogType logType = ServiceLogType.repair;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Log Service / Repair Entry',
                      style: Theme.of(ctx).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<ServiceLogType>(
                      initialValue: logType,
                      decoration: const InputDecoration(
                        labelText: 'Service Type',
                      ),
                      items: ServiceLogType.values
                          .map(
                            (t) => DropdownMenuItem(
                              value: t,
                              child: Text(t.label),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => logType = v);
                      },
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: selectedDate,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2050),
                        );
                        if (picked != null) {
                          setModalState(
                            () => selectedDate = AppFormatters.dateOnly(picked),
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Service / Repair Date',
                          suffixIcon: Icon(
                            Icons.calendar_today_rounded,
                            size: 18,
                          ),
                        ),
                        child: Text(AppFormatters.formatDate(selectedDate)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: issueCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Issue / Work Done *',
                        hintText: 'e.g., Replaced drainage pump, AC gas top-up',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: techNameCtrl,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              labelText: 'Technician / Center',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: techPhoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Technician Phone',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: costCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText:
                            'Cost (${context.read<VaultProvider>().settings.currencySymbol})',
                        hintText: '0 if covered under warranty',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Additional Notes',
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () {
                          if (issueCtrl.text.trim().isEmpty) return;
                          Navigator.of(ctx).pop(true);
                        },
                        child: const Text('Save Service Log'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      final log = ServiceLog(
        id: const Uuid().v4(),
        applianceId: bundle.appliance.id,
        serviceDate: selectedDate,
        issueSummary: issueCtrl.text.trim(),
        technicianName: techNameCtrl.text.trim(),
        technicianPhone: techPhoneCtrl.text.trim(),
        cost: double.tryParse(costCtrl.text.replaceAll(',', '').trim()) ?? 0,
        logType: logType,
        notes: notesCtrl.text.trim(),
      );
      await context.read<VaultProvider>().addServiceLog(log);
    }

    issueCtrl.dispose();
    techNameCtrl.dispose();
    techPhoneCtrl.dispose();
    costCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _confirmDeleteAppliance(ApplianceBundle bundle) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Appliance?'),
        content: Text(
          'This permanently deletes "${bundle.appliance.productName}", its attached bills/AMC PDFs, and all service logs.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await context.read<VaultProvider>().deleteAppliance(bundle.appliance.id);
      if (mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final vault = context.watch<VaultProvider>();
    final bundle = vault.bundleById(widget.applianceId);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (bundle == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Appliance Details')),
        body: const Center(child: Text('Appliance not found.')),
      );
    }

    final item = bundle.appliance;
    final amc = bundle.extendedWarranty;
    final status = bundle.status(leadDays: vault.settings.alertLeadDays);
    final daysLeft = bundle.daysRemaining();
    final docs = _collectDocuments(bundle);

    // Compute warranty progress bar ratio
    final totalSpanDays = bundle.effectiveExpiryDate
        .difference(AppFormatters.dateOnly(item.purchaseDate))
        .inDays
        .clamp(1, 100000);
    final elapsedDays = AppFormatters.dateOnly(DateTime.now())
        .difference(AppFormatters.dateOnly(item.purchaseDate))
        .inDays
        .clamp(0, totalSpanDays);
    final progress = (elapsedDays / totalSpanDays).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        title: Text(item.brand.isNotEmpty ? item.brand : 'Appliance Details'),
        actions: [
          IconButton(
            tooltip: 'Edit appliance',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AddEditApplianceScreen(existingBundle: bundle),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Delete appliance',
            icon: Icon(Icons.delete_outline_rounded, color: scheme.error),
            onPressed: () => _confirmDeleteAppliance(bundle),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
        children: [
          // Hero Summary Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Center(
                          child: Text(
                            item.brandInitials,
                            style: TextStyle(
                              color: scheme.onPrimaryContainer,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.productName,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${item.brand}${item.model.isNotEmpty ? ' · ${item.model}' : ''}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      StatusPill(status: status),
                      const SizedBox(width: 8),
                      Chip(
                        avatar: const Icon(
                          Icons.meeting_room_outlined,
                          size: 15,
                        ),
                        label: Text(item.roomOrOwner),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Coverage Timeline',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        AppFormatters.formatDaysDelta(daysLeft),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Bought ${AppFormatters.formatDate(item.purchaseDate)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        'Valid till ${AppFormatters.formatDate(bundle.effectiveExpiryDate)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Quick Actions: Copy Serial, Call Customer Care, 1-Tap Claim Kit PDF
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _copySerial(item.serialOrImei),
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: const Text('Copy Serial'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _dialPhone(item.customerCarePhone),
                  icon: const Icon(Icons.call_rounded, size: 17),
                  label: const Text('Call Care'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _generatingClaimKit
                  ? null
                  : () => _generateAndShareClaimKit(bundle),
              icon: _generatingClaimKit
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.picture_as_pdf_rounded),
              label: Text(
                _generatingClaimKit
                    ? 'Building Claim Kit PDF...'
                    : 'Generate & Share 1-Tap Claim Kit PDF',
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Attached Bills, Warranty Card & AMC Zoomable Viewer Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Stored Documents (${docs.length})',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (docs.isNotEmpty)
                TextButton.icon(
                  onPressed: () => _openDocuments(bundle, initialIndex: 0),
                  icon: const Icon(Icons.zoom_in_rounded, size: 18),
                  label: const Text('Open Viewer'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (docs.isEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.upload_file_outlined),
                title: const Text('No bill or AMC document attached'),
                subtitle: const Text('Tap Edit above to attach photos or PDFs'),
                trailing: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          AddEditApplianceScreen(existingBundle: bundle),
                    ),
                  ),
                  child: const Text('Attach'),
                ),
              ),
            )
          else
            SizedBox(
              height: 104,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: docs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, idx) {
                  final d = docs[idx];
                  final isPdf = FileStorageService.isPdfPath(d.relativePath);
                  return SizedBox(
                    width: 158,
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _openDocuments(bundle, initialIndex: idx),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    isPdf
                                        ? Icons.picture_as_pdf_rounded
                                        : Icons.image_rounded,
                                    color: scheme.primary,
                                    size: 22,
                                  ),
                                  const Spacer(),
                                  Icon(
                                    Icons.open_in_full_rounded,
                                    size: 16,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    d.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    isPdf ? 'Multi-page PDF' : 'Zoomable Image',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

          const SizedBox(height: 20),

          // Specifications & Coverage Details
          Text(
            'Specifications & Coverage',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  _DetailRow(
                    label: 'Serial / IMEI',
                    value: item.serialOrImei.isEmpty
                        ? 'Not recorded'
                        : item.serialOrImei,
                    monospace: true,
                    trailing: item.serialOrImei.isNotEmpty
                        ? IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.copy_rounded, size: 17),
                            onPressed: () => _copySerial(item.serialOrImei),
                          )
                        : null,
                  ),
                  const Divider(height: 16),
                  _DetailRow(
                    label: 'Purchase Price',
                    value: AppFormatters.formatCurrency(
                      item.price,
                      currencyCode: vault.settings.currencyCode,
                      currencySymbol: vault.settings.currencySymbol,
                    ),
                  ),
                  const Divider(height: 16),
                  _DetailRow(
                    label: 'Store / Dealer',
                    value: item.storeName.isEmpty ? '—' : item.storeName,
                  ),
                  const Divider(height: 16),
                  _DetailRow(
                    label: 'Standard Warranty',
                    value:
                        '${item.warrantyMonths} months (Ends ${AppFormatters.formatDate(bundle.standardExpiryDate)})',
                  ),
                  if (amc != null) ...[
                    const Divider(height: 16),
                    _DetailRow(
                      label: 'Extended AMC',
                      value:
                          '${amc.planProvider} · Ends ${AppFormatters.formatDate(amc.expiryDate)} (${AppFormatters.formatCurrency(amc.planCost, currencyCode: vault.settings.currencyCode, currencySymbol: vault.settings.currencySymbol)})',
                    ),
                  ],
                  const Divider(height: 16),
                  _DetailRow(
                    label: 'Customer Care',
                    value: item.customerCarePhone.isEmpty
                        ? '—'
                        : item.customerCarePhone,
                  ),
                  if (item.serviceReminderEnabled &&
                      item.nextServiceDate != null) ...[
                    const Divider(height: 16),
                    _DetailRow(
                      label: 'Next Periodic Service',
                      value:
                          '${AppFormatters.formatDate(item.nextServiceDate!)} (Every ${item.serviceIntervalMonths}m)',
                    ),
                  ],
                  if (item.notes.trim().isNotEmpty) ...[
                    const Divider(height: 16),
                    _DetailRow(label: 'Notes', value: item.notes.trim()),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 22),

          // Service & Repair History Timeline
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Service & Repair History',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _showAddServiceLogSheet(bundle),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Log Entry'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ServiceLogTimeline(
            logs: bundle.serviceLogs,
            settings: vault.settings,
            onCallTechnician: _dialPhone,
            onDeleteLog: (log) async {
              await vault.deleteServiceLog(log.id);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Service log deleted.')),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.monospace = false,
    this.trailing,
  });

  final String label;
  final String value;
  final bool monospace;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 122,
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              fontFamily: monospace ? 'monospace' : null,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}
