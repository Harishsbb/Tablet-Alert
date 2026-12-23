import 'dart:io';

import 'package:flutter/material.dart';

import '../utils/constants.dart';

/// Full-screen multi-page prescription viewer with swipeable pages,
/// pinch-to-zoom, 90° rotate, Add Page, Replace Page, and Delete Page actions.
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
                'Add Page',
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
                        'Page ${_currentIndex + 1} of ${_paths.length}',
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
                        final file = File(_paths[index]);
                        if (!file.existsSync()) {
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
                                  'Prescription page file could not be found.',
                                  style: TextStyle(fontSize: 17),
                                ),
                              ],
                            ),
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
                                    child: Image.file(
                                      file,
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
                  horizontal: 12,
                  vertical: 12,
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
                    if (widget.onReplacePage != null)
                      _ViewerAction(
                        icon: Icons.image_outlined,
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 26, color: color),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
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
