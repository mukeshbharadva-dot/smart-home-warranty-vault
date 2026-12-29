import 'package:flutter/material.dart';

import '../models/appliance.dart';
import '../theme/app_theme.dart';

class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status, this.compact = false});

  final WarrantyStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ext =
        Theme.of(context).extension<WarrantyStatusColors>() ??
        WarrantyStatusColors.light;

    final (Color fg, Color bg, IconData icon) = switch (status) {
      WarrantyStatus.active => (
        ext.activeFg,
        ext.activeBg,
        Icons.verified_rounded,
      ),
      WarrantyStatus.underAmc => (ext.amcFg, ext.amcBg, Icons.shield_rounded),
      WarrantyStatus.expiringSoon => (
        ext.expiringFg,
        ext.expiringBg,
        Icons.schedule_rounded,
      ),
      WarrantyStatus.expired => (
        ext.expiredFg,
        ext.expiredBg,
        Icons.error_outline_rounded,
      ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 12 : 14, color: fg),
          const SizedBox(width: 4),
          Text(
            status.label,
            style: TextStyle(
              color: fg,
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
