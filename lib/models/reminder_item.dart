import 'appliance_bundle.dart';

enum ReminderKind {
  standardExpiry('Standard Warranty Expiry'),
  amcExpiry('Extended Warranty / AMC Expiry'),
  periodicService('Periodic Maintenance');

  const ReminderKind(this.label);

  final String label;
}

enum ReminderUrgency {
  overdue('Overdue'),
  urgent7d('Next 7 Days'),
  soon30d('Next 30 Days'),
  upcoming('Upcoming Later');

  const ReminderUrgency(this.label);

  final String label;
}

class ReminderItem {
  const ReminderItem({
    required this.id,
    required this.bundle,
    required this.kind,
    required this.dueDate,
    required this.daysUntilDue,
    required this.title,
    required this.subtitle,
  });

  final String id;
  final ApplianceBundle bundle;
  final ReminderKind kind;
  final DateTime dueDate;
  final int daysUntilDue;
  final String title;
  final String subtitle;

  ReminderUrgency get urgency {
    if (daysUntilDue < 0) return ReminderUrgency.overdue;
    if (daysUntilDue <= 7) return ReminderUrgency.urgent7d;
    if (daysUntilDue <= 30) return ReminderUrgency.soon30d;
    return ReminderUrgency.upcoming;
  }

  bool get isServiceTask => kind == ReminderKind.periodicService;
}
