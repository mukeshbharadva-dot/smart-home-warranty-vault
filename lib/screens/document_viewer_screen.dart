import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../services/file_storage_service.dart';

class VaultDocumentTab {
  const VaultDocumentTab({required this.label, required this.relativePath});

  final String label;
  final String relativePath;
}

/// Full-screen zoomable multi-page viewer supporting both images (JPG/PNG)
/// and multi-page PDF bills/warranty/AMC documents offline.
class DocumentViewerScreen extends StatefulWidget {
  const DocumentViewerScreen({
    super.key,
    required this.title,
    required this.documents,
    required this.fileStorage,
    this.initialIndex = 0,
  });

  final String title;
  final List<VaultDocumentTab> documents;
  final FileStorageService fileStorage;
  final int initialIndex;

  @override
  State<DocumentViewerScreen> createState() => _DocumentViewerScreenState();
}

class _DocumentViewerScreenState extends State<DocumentViewerScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: widget.documents.length,
      vsync: this,
      initialIndex: widget.initialIndex.clamp(0, widget.documents.length - 1),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _shareCurrent() async {
    final doc = widget.documents[_tabController.index];
    final file = await widget.fileStorage.resolveFile(doc.relativePath);
    if (file == null || !await file.exists()) return;
    await Share.shareXFiles([
      XFile(file.path),
    ], subject: '${widget.title} — ${doc.label}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Share document',
            icon: const Icon(Icons.share_rounded),
            onPressed: _shareCurrent,
          ),
        ],
        bottom: widget.documents.length > 1
            ? TabBar(
                controller: _tabController,
                isScrollable: true,
                tabs: widget.documents.map((d) => Tab(text: d.label)).toList(),
              )
            : null,
      ),
      body: TabBarView(
        controller: _tabController,
        physics: const NeverScrollableScrollPhysics(),
        children: widget.documents
            .map(
              (doc) => _SingleDocumentCanvas(
                document: doc,
                fileStorage: widget.fileStorage,
              ),
            )
            .toList(),
      ),
    );
  }
}

class _SingleDocumentCanvas extends StatefulWidget {
  const _SingleDocumentCanvas({
    required this.document,
    required this.fileStorage,
  });

  final VaultDocumentTab document;
  final FileStorageService fileStorage;

  @override
  State<_SingleDocumentCanvas> createState() => _SingleDocumentCanvasState();
}

class _SingleDocumentCanvasState extends State<_SingleDocumentCanvas> {
  final TransformationController _transformController =
      TransformationController();
  File? _resolvedFile;
  List<Uint8List>? _pdfPages;
  int _currentPdfPage = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDocument();
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  Future<void> _loadDocument() async {
    try {
      final file = await widget.fileStorage.resolveFile(
        widget.document.relativePath,
      );
      if (file == null || !await file.exists()) {
        setState(() {
          _error = 'Document file was not found in local vault storage.';
          _loading = false;
        });
        return;
      }

      if (FileStorageService.isPdfPath(file.path)) {
        final bytes = await file.readAsBytes();
        final pages = <Uint8List>[];
        await for (final page in Printing.raster(bytes, dpi: 160)) {
          pages.add(await page.toPng());
        }
        if (!mounted) return;
        setState(() {
          _resolvedFile = file;
          _pdfPages = pages;
          _loading = false;
        });
      } else {
        if (!mounted) return;
        setState(() {
          _resolvedFile = file;
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not render document: $e';
        _loading = false;
      });
    }
  }

  void _resetZoom() {
    _transformController.value = Matrix4.identity();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.broken_image_outlined, size: 48, color: scheme.error),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }

    final isPdf = _pdfPages != null;
    final pageCount = _pdfPages?.length ?? 1;

    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            onDoubleTap: _resetZoom,
            child: InteractiveViewer(
              transformationController: _transformController,
              minScale: 0.75,
              maxScale: 5.0,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: isPdf
                      ? (_pdfPages!.isEmpty
                            ? const Text('PDF has no pages')
                            : Image.memory(
                                _pdfPages![_currentPdfPage],
                                fit: BoxFit.contain,
                              ))
                      : Image.file(_resolvedFile!, fit: BoxFit.contain),
                ),
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Pinch to zoom · Double-tap to reset',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
                if (isPdf && pageCount > 1)
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left_rounded),
                        onPressed: _currentPdfPage > 0
                            ? () {
                                _resetZoom();
                                setState(() => _currentPdfPage--);
                              }
                            : null,
                      ),
                      Text(
                        'Page ${_currentPdfPage + 1} / $pageCount',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right_rounded),
                        onPressed: _currentPdfPage < pageCount - 1
                            ? () {
                                _resetZoom();
                                setState(() => _currentPdfPage++);
                              }
                            : null,
                      ),
                    ],
                  )
                else
                  TextButton.icon(
                    onPressed: _resetZoom,
                    icon: const Icon(Icons.fit_screen_rounded, size: 18),
                    label: const Text('Reset Zoom'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
