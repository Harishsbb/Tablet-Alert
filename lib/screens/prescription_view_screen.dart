import 'package:flutter/foundation.dart';
import 'package:forui/forui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../services/image_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import '../widgets/rx_image.dart';

/// Dedicated multi-page prescription document viewer supporting both images
/// (JPG/PNG) and inserted PDF files with thumbnail navigation, zoom, rotate,
/// add page, replace, delete, and share.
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
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Page?', style: AppTypography.headline),
        content: Text(
          'Remove page ${_currentIndex + 1} from ${widget.title}? This cannot be undone.',
          style: AppTypography.body,
        ),
        actions: [
          FButton(
            variant: .outline,
            onPress: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FButton(
            variant: .destructive,
            onPress: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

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
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(FLucideIcons.arrowLeft, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          hasPages && _paths.length > 1
              ? '${widget.title} (${_currentIndex + 1}/${_paths.length})'
              : widget.title,
        ),
        actions: [
          if (widget.onAddPage != null)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: TextButton.icon(
                onPressed: _handleAddPage,
                icon: const Icon(
                  FLucideIcons.plus,
                  size: 16,
                  color: AppColors.electricLime,
                ),
                label: const Text(
                  'Add Page',
                  style: TextStyle(
                    color: AppColors.textOnDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (hasPages && _paths.length > 1)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(bottom: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Previous page',
                      onPressed: _currentIndex > 0
                          ? () => _goToPage(_currentIndex - 1)
                          : null,
                      icon: const Icon(FLucideIcons.chevronLeft, size: 20),
                    ),
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: _paths.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(width: AppSpacing.xs),
                          itemBuilder: (context, index) {
                            final active = index == _currentIndex;
                            final isPdf = ImageService.isPdfPath(_paths[index]);
                            return InkWell(
                              onTap: () => _goToPage(index),
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                width: 46,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: active
                                        ? AppColors.electricLime
                                        : AppColors.border,
                                    width: active ? 2.2 : 1,
                                  ),
                                  color: isPdf
                                      ? AppColors.errorBg
                                      : AppColors.surfaceMuted,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: isPdf
                                      ? const Center(
                                          child: Icon(
                                            FLucideIcons.fileText,
                                            size: 18,
                                            color: AppColors.error,
                                          ),
                                        )
                                      : RxImage(
                                          path: _paths[index],
                                          fit: BoxFit.cover,
                                        ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Next page',
                      onPressed: _currentIndex < _paths.length - 1
                          ? () => _goToPage(_currentIndex + 1)
                          : null,
                      icon: const Icon(FLucideIcons.chevronRight, size: 20),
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
                                  FLucideIcons.image,
                                  size: 48,
                                  color: AppColors.textSecondary,
                                ),
                                SizedBox(height: 12),
                                Text(
                                  'Prescription file could not be found.',
                                  style: AppTypography.bodyMedium,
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
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: AppColors.deepGreen,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusLg,
                              ),
                              border: Border.all(color: AppColors.borderOnDark),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusLg,
                              ),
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
                            FLucideIcons.fileText,
                            size: 56,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          const Text(
                            'No prescription pages found.',
                            style: AppTypography.subtitle,
                          ),
                          const SizedBox(height: AppSpacing.md),
                          FButton(
                            onPress: () => Navigator.of(context).pop(),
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
                  horizontal: AppSpacing.xs,
                  vertical: 8,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    if (!ImageService.isPdfPath(_paths[_currentIndex]))
                      _ViewerAction(
                        icon: _isZoomed
                            ? FLucideIcons.zoomOut
                            : FLucideIcons.zoomIn,
                        label: _isZoomed ? 'Reset' : 'Zoom',
                        onTap: _toggleZoom,
                      ),
                    _ViewerAction(
                      icon: FLucideIcons.rotateCw,
                      label: 'Rotate',
                      onTap: _rotateRight,
                    ),
                    _ViewerAction(
                      icon: FLucideIcons.share2,
                      label: 'Share',
                      onTap: _shareCurrentFile,
                    ),
                    if (widget.onReplacePage != null)
                      _ViewerAction(
                        icon: FLucideIcons.arrowLeftRight,
                        label: 'Replace',
                        onTap: _handleReplacePage,
                      ),
                    if (widget.onDeletePage != null)
                      _ViewerAction(
                        icon: FLucideIcons.trash2,
                        label: 'Delete',
                        color: AppColors.error,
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
                CircularProgressIndicator(color: AppColors.forestGreen),
                SizedBox(height: 12),
                Text(
                  'Rendering PDF prescription...',
                  style: AppTypography.bodyMuted,
                ),
              ],
            ),
          );
        }
        if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Text(
                'Could not preview this PDF on screen, but you can still tap Share below to open or send it.',
                textAlign: TextAlign.center,
                style: AppTypography.body,
              ),
            ),
          );
        }

        final pages = snapshot.data!;
        return InteractiveViewer(
          minScale: 0.8,
          maxScale: 4.5,
          child: ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.md),
            itemCount: pages.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (context, idx) {
              return Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            FLucideIcons.fileText,
                            size: 16,
                            color: AppColors.error,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'PDF Page ${idx + 1} of ${pages.length}',
                            style: AppTypography.label,
                          ),
                        ],
                      ),
                    ),
                    ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(AppSpacing.radiusCard),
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
    this.color = AppColors.textPrimary,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: 56,
          minHeight: AppSpacing.minTouchTarget,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
