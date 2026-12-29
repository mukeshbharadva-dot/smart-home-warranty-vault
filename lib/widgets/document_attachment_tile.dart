import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../services/file_storage_service.dart';

class DocumentAttachmentTile extends StatelessWidget {
  const DocumentAttachmentTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.currentPath,
    required this.onPickCamera,
    required this.onPickGallery,
    required this.onPickPdf,
    required this.onClear,
  });

  final String title;
  final String subtitle;
  final String? currentPath;
  final VoidCallback onPickCamera;
  final VoidCallback onPickGallery;
  final VoidCallback onPickPdf;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasFile = currentPath != null && currentPath!.isNotEmpty;
    final isPdf = FileStorageService.isPdfPath(currentPath);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: hasFile
              ? scheme.primary.withValues(alpha: 0.45)
              : scheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: hasFile
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  hasFile
                      ? (isPdf
                            ? Icons.picture_as_pdf_rounded
                            : Icons.image_rounded)
                      : Icons.upload_file_rounded,
                  color: hasFile
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      hasFile ? p.basename(currentPath!) : subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: hasFile
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasFile)
                IconButton(
                  tooltip: 'Remove attachment',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: onClear,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _ActionChipBtn(
                icon: Icons.camera_alt_outlined,
                label: 'Camera',
                onTap: onPickCamera,
              ),
              _ActionChipBtn(
                icon: Icons.photo_library_outlined,
                label: 'Gallery',
                onTap: onPickGallery,
              ),
              _ActionChipBtn(
                icon: Icons.picture_as_pdf_outlined,
                label: 'PDF File',
                onTap: onPickPdf,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionChipBtn extends StatelessWidget {
  const _ActionChipBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: scheme.primary),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
