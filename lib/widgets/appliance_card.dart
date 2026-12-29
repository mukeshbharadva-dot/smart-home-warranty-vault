import 'dart:io';

import 'package:flutter/material.dart';

import '../models/app_settings.dart';
import '../models/appliance_bundle.dart';
import '../services/file_storage_service.dart';
import '../utils/formatters.dart';
import 'status_pill.dart';

class ApplianceCard extends StatelessWidget {
  const ApplianceCard({
    super.key,
    required this.bundle,
    required this.settings,
    required this.fileStorage,
    required this.onTap,
  });

  final ApplianceBundle bundle;
  final AppSettings settings;
  final FileStorageService fileStorage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final item = bundle.appliance;
    final status = bundle.status(leadDays: settings.alertLeadDays);
    final daysLeft = bundle.daysRemaining();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _BillThumbnail(
                relativePath: item.billFilePath,
                brandInitials: item.brandInitials,
                categoryIcon: item.category.icon,
                fileStorage: fileStorage,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.productName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${item.brand}${item.model.isNotEmpty ? ' · ${item.model}' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(status: status, compact: true),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _MiniBadge(
                          icon: Icons.meeting_room_outlined,
                          label: item.roomOrOwner,
                        ),
                        _MiniBadge(
                          icon: item.category.icon,
                          label: item.category.label,
                        ),
                        if (bundle.extendedWarranty != null)
                          _MiniBadge(
                            icon: Icons.verified_user_outlined,
                            label: 'AMC',
                            highlight: true,
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppFormatters.formatCurrency(
                            item.price,
                            currencyCode: settings.currencyCode,
                            currencySymbol: settings.currencySymbol,
                          ),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: scheme.primary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${AppFormatters.formatDaysDelta(daysLeft)} · ${AppFormatters.formatShortDate(bundle.effectiveExpiryDate)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BillThumbnail extends StatelessWidget {
  const _BillThumbnail({
    required this.relativePath,
    required this.brandInitials,
    required this.categoryIcon,
    required this.fileStorage,
  });

  final String? relativePath;
  final String brandInitials;
  final IconData categoryIcon;
  final FileStorageService fileStorage;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isPdf = FileStorageService.isPdfPath(relativePath);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 64,
          height: 80,
          decoration: BoxDecoration(
            color: scheme.surfaceContainer,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: relativePath == null
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(categoryIcon, color: scheme.primary, size: 24),
                    const SizedBox(height: 4),
                    Text(
                      'No Bill',
                      style: TextStyle(
                        fontSize: 10,
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                )
              : isPdf
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.picture_as_pdf_rounded,
                      color: scheme.primary,
                      size: 26,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'PDF Bill',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  ],
                )
              : FutureBuilder<File?>(
                  future: fileStorage.resolveFile(relativePath),
                  builder: (context, snapshot) {
                    final file = snapshot.data;
                    if (file != null && file.existsSync()) {
                      return Image.file(
                        file,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(
                          Icons.receipt_long_rounded,
                          color: scheme.primary,
                        ),
                      );
                    }
                    return Icon(
                      Icons.receipt_long_rounded,
                      color: scheme.primary,
                    );
                  },
                ),
        ),
        Positioned(
          left: -4,
          top: -4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              brandInitials,
              style: TextStyle(
                color: scheme.onPrimary,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({
    required this.icon,
    required this.label,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: highlight ? scheme.primaryContainer : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: highlight
              ? scheme.primary.withValues(alpha: 0.3)
              : scheme.outlineVariant,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 12,
            color: highlight
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: highlight
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
