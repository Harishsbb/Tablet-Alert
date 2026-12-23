import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../services/image_service.dart';
import '../utils/constants.dart';
import '../widgets/rx_image.dart';

/// Full-screen multi-page prescription viewer supporting both image files
/// (JPG/PNG) and inserted PDF prescription documents across Android & Web.
class PrescriptionViewScreen extends StatefulWidget {
  const PrescriptionViewScreen({
    super.key,
    required this.imagePaths,
    required this.title,
    this.initialIndex = 0,
    this.onAddPage,
    this.onReplacePage,
    this.onDeletePage,
  });

  final List<String> imagePaths;
  final String title;
  final int initialIndex;
  final Future<List<String>> Function()? onAddPage;
  final Future<List<String>> Function(int index)? onReplacePage;
  final Future<List<String>> Function(int index)? onDeletePage;

  @override
  State<PrescriptionViewScreen> createState() => _PrescriptionViewScreenState();
}

class _PrescriptionViewScreenState extends State<PrescriptionViewScreen> {
  late PageController _pageController;
  late List<String> _paths;
  late int _currentIndex;
  final Map<int, int> _quarterTurnsByIndex = {};
  final TransformationController _transformController =
      TransformationController();
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _paths = List<String>.from(widget.imagePaths);
    _currentIndex = _paths.isEmpty
        ? 0
        : widget.initialIndex.clamp(0, _paths.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _transformController.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    setState(() {
      if (_isZoomed) {
        _transformController.value = Matrix4.identity();
        _isZoomed = false;
      } else {
        _transformController.value = Matrix4.diagonal3Values(2.0, 2.0, 1.0);
        _isZoomed = true;
      }
    });
  }

  void _rotateRight() {
    setState(() {
      final currentTurns = _quarterTurnsByIndex[_currentIndex] ?? 0;
      _quarterTurnsByIndex[_currentIndex] = (currentTurns + 1) % 4;
    });
  }

  void _goToPage(int index) {
    if (index < 0 || index >= _paths.length) return;
    _transformController.value = Matrix4.identity();
    _isZoomed = false;
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
    );
  }

  Future<void> _shareCurrentFile() async {
    if (_paths.isEmpty) return;
    final path = _paths[_currentIndex];
    if (!ImageService.instance.imageExists(path)) return;

    if (kIsWeb || ImageService.isDataUri(path)) {
      final bytes = await ImageService.instance.readBytes(path);
      if (bytes == null) return;
      final ext = ImageService.extensionFor(path);
      final mime = ext == '.pdf'
          ? 'application/pdf'
          : (ext == '.png' ? 'image/png' : 'image/jpeg');
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              name: 'prescription_${_currentIndex + 1}$ext',
              mimeType: mime,
            ),
          ],
          subject: widget.title,
        ),
      );
      return;
    }

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path)],
        subject: widget.title,
        text: '${widget.title} (File ${_currentIndex + 1} of ${_paths.length})',
      ),
    );
  }

  Future<void> _handleAddPage() async {
    if (widget.onAddPage == null) return;
    final updated = await widget.onAddPage!();
    if (!mounted) return;
    setState(() {
      _paths = List<String>.from(updated);
      if (_paths.isNotEmpty) {
        _currentIndex = _paths.length - 1;
        _pageController.jumpToPage(_currentIndex);
      }
    });
  }

  Future<void> _handleReplacePage() async {
    if (widget.onReplacePage == null || _paths.isEmpty) return;
    final updated = await widget.onReplacePage!(_currentIndex);
    if (!mounted) return;
    setState(() {
      _paths = List<String>.from(updated);
      if (_currentIndex >= _paths.length && _paths.isNotEmpty) {
        _currentIndex = _paths.length - 1;
      }
    });
  }

  Future<void> _handleDeletePage() async {
    if (widget.onDeletePage == null || _paths.isEmpty) return;
    final updated = await widget.onDeletePage!(_currentIndex);
    if (!mounted) return;
    if (updated.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _paths = List<String>.from(updated);
      _quarterTurnsByIndex.clear();
      if (_currentIndex >= _paths.length) {
        _currentIndex = _paths.length - 1;
      }
      _pageController.jumpToPage(_currentIndex);
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasPages = _paths.isNotEmpty;

    return Scaffold(
      backgroundColor: AppConstants.softLavender,
      appBar: AppBar(
        title: Text(
          hasPages && _paths.length > 1
              ? '${widget.title} (${_currentIndex + 1}/${_paths.length})'
              : widget.title,
        ),
        actions: [
          if (widget.onAddPage != null)
            TextButton.icon(
              onPressed: _handleAddPage,
              icon: const Icon(Icons.add_a_photo_outlined, color: Colors.white),
              label: const Text(
                'Add',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (hasPages && _paths.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: _currentIndex > 0
                          ? () => _goToPage(_currentIndex - 1)
                          : null,
                      icon: const Icon(Icons.chevron_left_rounded, size: 30),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppConstants.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppConstants.lavenderBorder),
                      ),
                      child: Text(
                        'Item ${_currentIndex + 1} of ${_paths.length}',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppConstants.deepPurple,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _currentIndex < _paths.length - 1
                          ? () => _goToPage(_currentIndex + 1)
                          : null,
                      icon: const Icon(Icons.chevron_right_rounded, size: 30),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: hasPages
                  ? PageView.builder(
                      controller: _pageController,
                      itemCount: _paths.length,
                      onPageChanged: (index) {
                        _transformController.value = Matrix4.identity();
                        setState(() {
                          _currentIndex = index;
                          _isZoomed = false;
                        });
                      },
                      itemBuilder: (context, index) {
                        final path = _paths[index];
                        if (!ImageService.instance.imageExists(path)) {
                          return const Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.broken_image_outlined,
                                  size: 64,
                                  color: AppConstants.textMuted,
                                ),
                                SizedBox(height: 12),
                                Text(
                                  'Prescription file could not be found.',
                                  style: TextStyle(fontSize: 17),
                                ),
                              ],
                            ),
                          );
                        }

                        if (ImageService.isPdfPath(path)) {
                          return _PdfDocumentPageView(
                            path: path,
                            quarterTurns: _quarterTurnsByIndex[index] ?? 0,
                          );
                        }

                        return Padding(
                          padding: const EdgeInsets.all(16),
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1F1629),
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: [
                                BoxShadow(
                                  color: AppConstants.primaryPurple.withValues(
                                    alpha: 0.16,
                                  ),
                                  blurRadius: 18,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(22),
                              child: InteractiveViewer(
                                transformationController: index == _currentIndex
                                    ? _transformController
                                    : null,
                                minScale: 0.8,
                                maxScale: 5.0,
                                child: Center(
                                  child: RotatedBox(
                                    quarterTurns:
                                        _quarterTurnsByIndex[index] ?? 0,
                                    child: RxImage(
                                      path: path,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    )
                  : Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.broken_image_outlined,
                            size: 72,
                            color: AppConstants.textMuted,
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'No prescription pages found.',
                            style: TextStyle(
                              color: AppConstants.textDark,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Go Back'),
                          ),
                        ],
                      ),
                    ),
            ),
            if (hasPages)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppConstants.white,
                  boxShadow: [
                    BoxShadow(
                      color: AppConstants.primaryPurple.withValues(alpha: 0.08),
                      blurRadius: 12,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    if (!ImageService.isPdfPath(_paths[_currentIndex]))
                      _ViewerAction(
                        icon: _isZoomed
                            ? Icons.zoom_out_rounded
                            : Icons.zoom_in_rounded,
                        label: _isZoomed ? 'Reset' : 'Zoom',
                        onTap: _toggleZoom,
                      ),
                    _ViewerAction(
                      icon: Icons.rotate_right_rounded,
                      label: 'Rotate',
                      onTap: _rotateRight,
                    ),
                    _ViewerAction(
                      icon: Icons.share_outlined,
                      label: 'Share',
                      onTap: _shareCurrentFile,
                    ),
                    if (widget.onReplacePage != null)
                      _ViewerAction(
                        icon: Icons.swap_horiz_rounded,
                        label: 'Replace',
                        onTap: _handleReplacePage,
                      ),
                    if (widget.onDeletePage != null)
                      _ViewerAction(
                        icon: Icons.delete_outline,
                        label: 'Delete',
                        color: AppConstants.urgentRed,
                        onTap: _handleDeletePage,
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Renders all pages of an inserted `.pdf` prescription offline using
/// `printing`'s cross-platform PDF rasterizer.
class _PdfDocumentPageView extends StatefulWidget {
  const _PdfDocumentPageView({
    required this.path,
    required this.quarterTurns,
  });

  final String path;
  final int quarterTurns;

  @override
  State<_PdfDocumentPageView> createState() => _PdfDocumentPageViewState();
}

class _PdfDocumentPageViewState extends State<_PdfDocumentPageView> {
  late Future<List<Uint8List>> _pagesFuture;

  @override
  void initState() {
    super.initState();
    _pagesFuture = _rasterizePdf();
  }

  @override
  void didUpdateWidget(covariant _PdfDocumentPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path) {
      _pagesFuture = _rasterizePdf();
    }
  }

  Future<List<Uint8List>> _rasterizePdf() async {
    final bytes = await ImageService.instance.readBytes(widget.path);
    if (bytes == null || bytes.isEmpty) return const [];
    final pageImages = <Uint8List>[];
    await for (final page in Printing.raster(bytes, dpi: 150)) {
      pageImages.add(await page.toPng());
    }
    return pageImages;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Uint8List>>(
      future: _pagesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: AppConstants.primaryPurple),
                SizedBox(height: 12),
                Text('Rendering PDF prescription...'),
              ],
            ),
          );
        }
        if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Could not preview this PDF on screen, but you can still tap Share below to open or send it.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
            ),
          );
        }

        final pages = snapshot.data!;
        return InteractiveViewer(
          minScale: 0.8,
          maxScale: 4.5,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: pages.length,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (context, idx) {
              return Container(
                decoration: BoxDecoration(
                  color: AppConstants.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppConstants.lavenderBorder),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.picture_as_pdf_rounded,
                            size: 18,
                            color: AppConstants.urgentRed,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'PDF Page ${idx + 1} of ${pages.length}',
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppConstants.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(16),
                      ),
                      child: RotatedBox(
                        quarterTurns: widget.quarterTurns,
                        child: Image.memory(
                          pages[idx],
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ViewerAction extends StatelessWidget {
  const _ViewerAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = AppConstants.textDark,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 25, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
