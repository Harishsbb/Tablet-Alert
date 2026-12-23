import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/image_service.dart';
import '../utils/constants.dart';

/// Displays an image prescription from either a local file path (Android) or
/// an inline `data:` URI (Web) without calling `dart:io` `File` on Web.
class RxImage extends StatelessWidget {
  const RxImage({
    super.key,
    required this.path,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  final String path;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (ImageService.isDataUri(path)) {
      final bytes = ImageService.decodeDataUri(path);
      if (bytes == null) {
        return _brokenFallback();
      }
      return Image.memory(
        bytes,
        width: width,
        height: height,
        fit: fit,
      );
    }

    if (kIsWeb) {
      return _brokenFallback();
    }

    return Image.file(
      File(path),
      width: width,
      height: height,
      fit: fit,
    );
  }

  Widget _brokenFallback() {
    return Container(
      width: width ?? 58,
      height: height ?? 58,
      color: AppConstants.softLavender,
      child: const Icon(
        Icons.broken_image_outlined,
        color: AppConstants.textMuted,
      ),
    );
  }
}
