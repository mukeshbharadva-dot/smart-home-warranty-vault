import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static final DateFormat _displayDate = DateFormat('dd MMM yyyy');
  static final DateFormat _shortDate = DateFormat('dd MMM');
  static final DateFormat _monthYear = DateFormat('MMM yyyy');

  /// Adds calendar [months] cleanly, clamping end-of-month overflow
  /// (e.g., Jan 31 + 1 month -> Feb 28/29).
  static DateTime addMonths(DateTime date, int months) {
    final totalMonths = (date.year * 12 + (date.month - 1)) + months;
    final targetYear = totalMonths ~/ 12;
    final targetMonth = (totalMonths % 12) + 1;
    final lastDayOfTargetMonth = DateTime(targetYear, targetMonth + 1, 0).day;
    final clampedDay = date.day > lastDayOfTargetMonth
        ? lastDayOfTargetMonth
        : date.day;
    return DateTime(targetYear, targetMonth, clampedDay);
  }

  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static String formatDate(DateTime date) => _displayDate.format(date);

  static String formatShortDate(DateTime date) => _shortDate.format(date);

  static String formatMonthYear(DateTime date) => _monthYear.format(date);

  /// Formats monetary values using Indian grouping for INR (e.g. ₹1,19,999)
  /// and standard grouping for other currencies.
  static String formatCurrency(
    double amount, {
    String currencyCode = 'INR',
    String currencySymbol = '₹',
    bool compact = false,
  }) {
    if (compact) {
      if (currencyCode == 'INR') {
        if (amount >= 10000000) {
          return '$currencySymbol${(amount / 10000000).toStringAsFixed(2)}Cr';
        }
        if (amount >= 100000) {
          return '$currencySymbol${(amount / 100000).toStringAsFixed(2)}L';
        }
        if (amount >= 1000) {
          return '$currencySymbol${(amount / 1000).toStringAsFixed(1)}K';
        }
      } else {
        if (amount >= 1000000) {
          return '$currencySymbol${(amount / 1000000).toStringAsFixed(1)}M';
        }
        if (amount >= 1000) {
          return '$currencySymbol${(amount / 1000).toStringAsFixed(1)}K';
        }
      }
    }

    final locale = currencyCode == 'INR' ? 'en_IN' : 'en_US';
    final hasDecimals = (amount - amount.truncateToDouble()).abs() >= 0.01;
    final formatter = NumberFormat.currency(
      locale: locale,
      symbol: currencySymbol,
      decimalDigits: hasDecimals ? 2 : 0,
    );
    return formatter.format(amount);
  }

  static String formatDaysDelta(int days) {
    if (days == 0) return 'Due today';
    if (days == 1) return '1 day left';
    if (days > 1 && days < 60) return '$days days left';
    if (days >= 60 && days < 365) {
      final months = (days / 30).round();
      return '$months ${months == 1 ? 'month' : 'months'} left';
    }
    if (days >= 365) {
      final years = days / 365;
      return '${years.toStringAsFixed(years >= 2 ? 0 : 1)} yrs left';
    }
    final overdue = days.abs();
    return overdue == 1 ? 'Expired 1 day ago' : 'Expired $overdue days ago';
  }

  static String sanitizePhone(String raw) {
    return raw.replaceAll(RegExp(r'[^0-9+\-*#]'), '');
  }
}
