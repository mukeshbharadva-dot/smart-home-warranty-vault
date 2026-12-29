import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

class PermissionService {
  PermissionService._();

  static Future<bool> ensureCameraPermission(BuildContext context) async {
    return _ensurePermission(
      context: context,
      permission: Permission.camera,
      title: 'Camera Access Needed',
      rationale: 'Allow camera access to scan appliance bills and warranty cards with offline OCR.',
    );
  }

  static Future<bool> ensurePhotosOrStoragePermission(
    BuildContext context,
  ) async {
    if (Platform.isIOS) {
      return _ensurePermission(
        context: context,
        permission: Permission.photos,
        title: 'Photo Library Access Needed',
        rationale: 'Allow photo access to pick existing invoices and warranty cards from your gallery.',
      );
    }

    // Android 13+ uses READ_MEDIA_IMAGES (`Permission.photos`);
    // Android <=12 falls back to `Permission.storage`.
    final photosStatus = await Permission.photos.status;
    if (photosStatus.isGranted || photosStatus.isLimited) return true;

    final reqPhotos = await Permission.photos.request();
    if (reqPhotos.isGranted || reqPhotos.isLimited) return true;

    final storageStatus = await Permission.storage.request();
    if (storageStatus.isGranted) return true;

    if (context.mounted &&
        (reqPhotos.isPermanentlyDenied || storageStatus.isPermanentlyDenied)) {
      await _showSettingsDialog(
        context,
        title: 'Gallery / Storage Access Denied',
        message: 'Please enable Photos or Storage access in App Settings to attach invoice images.',
      );
    }
    return false;
  }

  static Future<bool> ensureNotificationPermission(BuildContext context) async {
    return _ensurePermission(
      context: context,
      permission: Permission.notification,
      title: 'Notification Access',
      rationale: 'Enable notifications to receive 30-day & 7-day warranty expiry and maintenance alerts.',
    );
  }

  static Future<bool> _ensurePermission({
    required BuildContext context,
    required Permission permission,
    required String title,
    required String rationale,
  }) async {
    final current = await permission.status;
    if (current.isGranted || current.isLimited) return true;

    final result = await permission.request();
    if (result.isGranted || result.isLimited) return true;

    if (context.mounted) {
      if (result.isPermanentlyDenied) {
        await _showSettingsDialog(context, title: title, message: rationale);
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$title: $rationale')));
      }
    }
    return false;
  }

  static Future<void> _showSettingsDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Not Now'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              openAppSettings();
            },
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }
}
