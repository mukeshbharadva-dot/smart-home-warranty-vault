import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/app_settings.dart';
import '../models/appliance_bundle.dart';
import '../utils/formatters.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'warranty_vault_alerts';
  static const String _channelName = 'Warranty & Service Alerts';
  static const String _channelDesc =
      'Local reminders for expiring warranties, AMCs, and periodic appliance maintenance.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;

    tz_data.initializeTimeZones();
    try {
      final timeZoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timeZoneName));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
    );

    await _plugin.initialize(initSettings);
    _initialized = true;
  }

  Future<bool> requestPermissions() async {
    await initialize();
    bool granted = true;

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin != null) {
      final res = await androidPlugin.requestNotificationsPermission();
      if (res != null) granted = res;
    }

    final iosPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (iosPlugin != null) {
      final res = await iosPlugin.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      if (res != null) granted = res;
    }
    return granted;
  }

  Future<void> showTestNotification() async {
    await initialize();
    await _plugin.show(
      999901,
      'Warranty Vault Pro Alerts Active',
      'You will receive offline 30-day & 7-day warranty and service reminders.',
      _notificationDetails(),
    );
  }

  /// Re-synchronizes all local scheduled notifications across the entire vault.
  Future<void> rescheduleAll(
    List<ApplianceBundle> bundles,
    AppSettings settings,
  ) async {
    try {
      await initialize();
      await _plugin.cancelAll();
      for (final bundle in bundles) {
        await scheduleForBundle(bundle, settings);
      }
    } catch (e) {
      debugPrint('Notification reschedule skipped: $e');
    }
  }

  Future<void> scheduleForBundle(
    ApplianceBundle bundle,
    AppSettings settings,
  ) async {
    try {
      await initialize();
      final appliance = bundle.appliance;
      final leadDays = settings.alertLeadDays;

      // Cancel existing slots (0..5) for this appliance
      for (int slot = 0; slot < 6; slot++) {
        await _plugin.cancel(_notificationId(appliance.id, slot));
      }

      // 1) Standard warranty expiry alerts (leadDays & 7-day urgent)
      final stdExpiry = bundle.standardExpiryDate;
      await _scheduleAlert(
        id: _notificationId(appliance.id, 0),
        targetDate: stdExpiry.subtract(Duration(days: leadDays)),
        title: '${appliance.productName} warranty expiring soon',
        body:
            'Standard warranty ends on ${AppFormatters.formatDate(stdExpiry)} ($leadDays-day notice).',
      );
      if (leadDays != 7) {
        await _scheduleAlert(
          id: _notificationId(appliance.id, 1),
          targetDate: stdExpiry.subtract(const Duration(days: 7)),
          title: '7 days left: ${appliance.productName} warranty',
          body:
              'Standard warranty expires on ${AppFormatters.formatDate(stdExpiry)}. Check Claim Kit or renew AMC.',
        );
      }

      // 2) Extended Warranty / AMC expiry alerts
      final amc = bundle.extendedWarranty;
      if (amc != null) {
        final amcExpiry = AppFormatters.dateOnly(amc.expiryDate);
        await _scheduleAlert(
          id: _notificationId(appliance.id, 2),
          targetDate: amcExpiry.subtract(Duration(days: leadDays)),
          title: '${appliance.productName} AMC expiring soon',
          body:
              '${amc.planProvider} coverage ends on ${AppFormatters.formatDate(amcExpiry)}.',
        );
        if (leadDays != 7) {
          await _scheduleAlert(
            id: _notificationId(appliance.id, 3),
            targetDate: amcExpiry.subtract(const Duration(days: 7)),
            title: '7 days left: ${appliance.productName} AMC',
            body:
                '${amc.planProvider} plan expires on ${AppFormatters.formatDate(amcExpiry)}.',
          );
        }
      }

      // 3) Periodic service maintenance reminders
      if (appliance.serviceReminderEnabled &&
          appliance.nextServiceDate != null) {
        final serviceDate = AppFormatters.dateOnly(appliance.nextServiceDate!);
        await _scheduleAlert(
          id: _notificationId(appliance.id, 4),
          targetDate: serviceDate.subtract(const Duration(days: 7)),
          title: 'Upcoming service: ${appliance.productName}',
          body:
              'Periodic maintenance scheduled for ${AppFormatters.formatDate(serviceDate)} (${appliance.roomOrOwner}).',
        );
        await _scheduleAlert(
          id: _notificationId(appliance.id, 5),
          targetDate: serviceDate,
          title: 'Service due today: ${appliance.productName}',
          body:
              'Time for scheduled ${appliance.serviceIntervalMonths}-month maintenance.',
        );
      }
    } catch (e) {
      debugPrint('Failed scheduling alerts for ${bundle.appliance.id}: $e');
    }
  }

  Future<void> cancelForAppliance(String applianceId) async {
    try {
      await initialize();
      for (int slot = 0; slot < 6; slot++) {
        await _plugin.cancel(_notificationId(applianceId, slot));
      }
    } catch (_) {}
  }

  Future<void> _scheduleAlert({
    required int id,
    required DateTime targetDate,
    required String title,
    required String body,
  }) async {
    final scheduled = tz.TZDateTime(
      tz.local,
      targetDate.year,
      targetDate.month,
      targetDate.day,
      9, // 9:00 AM local reminder
      0,
    );

    if (scheduled.isBefore(tz.TZDateTime.now(tz.local))) {
      return;
    }

    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduled,
      _notificationDetails(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  NotificationDetails _notificationDetails() {
    return const NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }

  /// Deterministic positive 31-bit notification ID per appliance & slot.
  static int _notificationId(String applianceId, int slot) {
    int hash = 2166136261;
    for (final unit in applianceId.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0x7FFFFFFF;
    }
    return ((hash % 300000000) * 6 + slot) & 0x7FFFFFFF;
  }
}
