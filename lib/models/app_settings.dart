import 'package:flutter/material.dart';

class SupportedCurrency {
  const SupportedCurrency({
    required this.code,
    required this.symbol,
    required this.label,
  });

  final String code;
  final String symbol;
  final String label;

  static const List<SupportedCurrency> all = [
    SupportedCurrency(code: 'INR', symbol: '₹', label: 'Indian Rupee (₹)'),
    SupportedCurrency(code: 'USD', symbol: '\$', label: 'US Dollar (\$)'),
    SupportedCurrency(code: 'EUR', symbol: '€', label: 'Euro (€)'),
    SupportedCurrency(code: 'GBP', symbol: '£', label: 'British Pound (£)'),
    SupportedCurrency(code: 'AED', symbol: 'AED ', label: 'UAE Dirham (AED)'),
  ];

  static SupportedCurrency byCode(String code) {
    return all.firstWhere((c) => c.code == code, orElse: () => all.first);
  }
}

class AppSettings {
  const AppSettings({
    this.biometricLockEnabled = false,
    this.alertLeadDays = 30,
    this.currencyCode = 'INR',
    this.currencySymbol = '₹',
    this.themeMode = ThemeMode.system,
  });

  final bool biometricLockEnabled;
  final int alertLeadDays;
  final String currencyCode;
  final String currencySymbol;
  final ThemeMode themeMode;

  AppSettings copyWith({
    bool? biometricLockEnabled,
    int? alertLeadDays,
    String? currencyCode,
    String? currencySymbol,
    ThemeMode? themeMode,
  }) {
    return AppSettings(
      biometricLockEnabled: biometricLockEnabled ?? this.biometricLockEnabled,
      alertLeadDays: alertLeadDays ?? this.alertLeadDays,
      currencyCode: currencyCode ?? this.currencyCode,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      themeMode: themeMode ?? this.themeMode,
    );
  }

  Map<String, String> toKeyValueMap() {
    return {
      'biometric_lock_enabled': biometricLockEnabled ? '1' : '0',
      'alert_lead_days': alertLeadDays.toString(),
      'currency_code': currencyCode,
      'currency_symbol': currencySymbol,
      'theme_mode': themeMode.name,
    };
  }

  factory AppSettings.fromKeyValueMap(Map<String, String> map) {
    final code = map['currency_code'] ?? 'INR';
    final currency = SupportedCurrency.byCode(code);
    final themeName = map['theme_mode'] ?? 'system';
    final themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == themeName,
      orElse: () => ThemeMode.system,
    );
    return AppSettings(
      biometricLockEnabled: map['biometric_lock_enabled'] == '1',
      alertLeadDays: int.tryParse(map['alert_lead_days'] ?? '') ?? 30,
      currencyCode: currency.code,
      currencySymbol: map['currency_symbol'] ?? currency.symbol,
      themeMode: themeMode,
    );
  }
}
