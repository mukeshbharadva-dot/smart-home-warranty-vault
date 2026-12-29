import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/reminder_item.dart';
import '../providers/vault_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'appliance_detail_screen.dart';

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  _ReminderFilter _filter = _ReminderFilter.all;

  Future<void> _showMarkServiceDoneSheet(ReminderItem item) async {
    final summaryCtrl = TextEditingController(
      text:
          'Scheduled ${item.bundle.appliance.serviceIntervalMonths}-month maintenance',
    );
    final techNameCtrl = TextEditingController();
    final techPhoneCtrl = TextEditingController();
    final costCtrl = TextEditingController(text: '0');
    final notesCtrl = TextEditingController();
    DateTime completedDate = AppFormatters.dateOnly(DateTime.now());

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final nextCycle = AppFormatters.addMonths(
              completedDate,
              item.bundle.appliance.serviceIntervalMonths,
            );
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
                      'Mark Service Done',
                      style: Theme.of(ctx).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.bundle.appliance.productName} · Next reminder will auto-schedule for ${AppFormatters.formatDate(nextCycle)}.',
                      style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                        color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    InkWell(
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: completedDate,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2050),
                        );
                        if (picked != null) {
                          setModalState(
                            () =>
                                completedDate = AppFormatters.dateOnly(picked),
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Service Completion Date',
                          suffixIcon: Icon(
                            Icons.calendar_today_rounded,
                            size: 18,
                          ),
                        ),
                        child: Text(AppFormatters.formatDate(completedDate)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: summaryCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Service Work Summary',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: techNameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Technician Name',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: techPhoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Phone',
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
                            'Service Cost (${context.read<VaultProvider>().settings.currencySymbol})',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Notes (Optional)',
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => Navigator.of(ctx).pop(true),
                        icon: const Icon(Icons.check_circle_rounded),
                        label: const Text('Log Service & Schedule Next Cycle'),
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

    if (confirmed == true && mounted) {
      final vault = context.read<VaultProvider>();
      final nextDue = await vault.markServiceDone(
        appliance: item.bundle.appliance,
        completedDate: completedDate,
        summary: summaryCtrl.text.trim().isEmpty
            ? 'Periodic Maintenance Completed'
            : summaryCtrl.text.trim(),
        technicianName: techNameCtrl.text.trim(),
        technicianPhone: techPhoneCtrl.text.trim(),
        cost: double.tryParse(costCtrl.text.replaceAll(',', '').trim()) ?? 0,
        notes: notesCtrl.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Logged in Service History! Next service scheduled for ${AppFormatters.formatDate(nextDue)}.',
          ),
        ),
      );
    }

    summaryCtrl.dispose();
    techNameCtrl.dispose();
    techPhoneCtrl.dispose();
    costCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vault = context.watch<VaultProvider>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final statusColors =
        theme.extension<WarrantyStatusColors>() ?? WarrantyStatusColors.light;

    final allReminders = vault.upcomingReminders();
    final filtered = allReminders.where((r) {
      switch (_filter) {
        case _ReminderFilter.all:
          return true;
        case _ReminderFilter.warranties:
          return !r.isServiceTask;
        case _ReminderFilter.service:
          return r.isServiceTask;
      }
    }).toList();

    final overdueCount = filtered
        .where((r) => r.urgency == ReminderUrgency.overdue)
        .length;
    final urgent7Count = filtered
        .where((r) => r.urgency == ReminderUrgency.urgent7d)
        .length;
    final soon30Count = filtered
        .where((r) => r.urgency == ReminderUrgency.soon30d)
        .length;

    final grouped = <ReminderUrgency, List<ReminderItem>>{};
    for (final item in filtered) {
      grouped.putIfAbsent(item.urgency, () => []).add(item);
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Reminders & Calendar'),
            Text(
              'Expirations & Maintenance Schedule',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          // Urgency Overview Strip
          Row(
            children: [
              _UrgencyCounter(
                label: 'Overdue',
                count: overdueCount,
                color: statusColors.expiredFg,
                bgColor: statusColors.expiredBg,
              ),
              const SizedBox(width: 8),
              _UrgencyCounter(
                label: 'Next 7d',
                count: urgent7Count,
                color: statusColors.expiringFg,
                bgColor: statusColors.expiringBg,
              ),
              const SizedBox(width: 8),
              _UrgencyCounter(
                label: 'Next 30d',
                count: soon30Count,
                color: statusColors.amcFg,
                bgColor: statusColors.amcBg,
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Filter Segmented Button
          SegmentedButton<_ReminderFilter>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: _ReminderFilter.all,
                label: FittedBox(fit: BoxFit.scaleDown, child: Text('All')),
                icon: Icon(Icons.event_note_rounded, size: 16),
              ),
              ButtonSegment(
                value: _ReminderFilter.warranties,
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Warranties'),
                ),
                icon: Icon(Icons.verified_user_outlined, size: 16),
              ),
              ButtonSegment(
                value: _ReminderFilter.service,
                label: FittedBox(fit: BoxFit.scaleDown, child: Text('Service')),
                icon: Icon(Icons.build_outlined, size: 16),
              ),
            ],
            selected: {_filter},
            onSelectionChanged: (s) => setState(() => _filter = s.first),
          ),
          const SizedBox(height: 18),

          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Column(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 52,
                    color: scheme.primary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'All caught up!',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'No upcoming warranty expirations or maintenance tasks in this view.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )
          else
            for (final tier in ReminderUrgency.values)
              if (grouped[tier] != null && grouped[tier]!.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, top: 4),
                  child: Row(
                    children: [
                      Text(
                        tier.label,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${grouped[tier]!.length}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ...grouped[tier]!.map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ReminderCard(
                      item: item,
                      statusColors: statusColors,
                      onOpenDetails: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => ApplianceDetailScreen(
                            applianceId: item.bundle.appliance.id,
                          ),
                        ),
                      ),
                      onMarkServiceDone: item.isServiceTask
                          ? () => _showMarkServiceDoneSheet(item)
                          : null,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
        ],
      ),
    );
  }
}

enum _ReminderFilter { all, warranties, service }

class _UrgencyCounter extends StatelessWidget {
  const _UrgencyCounter({
    required this.label,
    required this.count,
    required this.color,
    required this.bgColor,
  });

  final String label;
  final int count;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$count',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.item,
    required this.statusColors,
    required this.onOpenDetails,
    this.onMarkServiceDone,
  });

  final ReminderItem item;
  final WarrantyStatusColors statusColors;
  final VoidCallback onOpenDetails;
  final VoidCallback? onMarkServiceDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final (Color badgeFg, Color badgeBg) = switch (item.urgency) {
      ReminderUrgency.overdue => (
        statusColors.expiredFg,
        statusColors.expiredBg,
      ),
      ReminderUrgency.urgent7d => (
        statusColors.expiringFg,
        statusColors.expiringBg,
      ),
      ReminderUrgency.soon30d => (statusColors.amcFg, statusColors.amcBg),
      ReminderUrgency.upcoming => (
        statusColors.activeFg,
        statusColors.activeBg,
      ),
    };

    final icon = switch (item.kind) {
      ReminderKind.standardExpiry => Icons.verified_outlined,
      ReminderKind.amcExpiry => Icons.shield_outlined,
      ReminderKind.periodicService => Icons.build_circle_outlined,
    };

    final deltaLabel = item.daysUntilDue == 0
        ? 'Today'
        : item.daysUntilDue > 0
        ? 'In ${item.daysUntilDue}d'
        : '${item.daysUntilDue.abs()}d overdue';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenDetails,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 46,
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${item.dueDate.day}',
                          style: TextStyle(
                            color: badgeFg,
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            height: 1.1,
                          ),
                        ),
                        Text(
                          AppFormatters.formatMonthYear(item.dueDate)
                              .split(' ')
                              .first
                              .toUpperCase(),
                          style: TextStyle(
                            color: badgeFg,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(icon, size: 15, color: scheme.primary),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                item.kind.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: badgeBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                deltaLabel,
                                style: TextStyle(
                                  color: badgeFg,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item.bundle.appliance.productName,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (onMarkServiceDone != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: onMarkServiceDone,
                    icon: const Icon(Icons.task_alt_rounded, size: 18),
                    label: const Text('Mark Service Done & Schedule Next'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
