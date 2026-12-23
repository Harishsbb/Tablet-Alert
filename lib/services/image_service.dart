import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Handles selecting, capturing, persisting, and deleting prescription images locally.
class ImageService {
  ImageService._();

  static final ImageService instance = ImageService._();

  final ImagePicker _picker = ImagePicker();
  final Uuid _uuid = const Uuid();

  /// Picks an image from the device gallery and copies it to permanent app storage.
  Future<String?> pickFromGallery() async {
    return _pickAndPersist(ImageSource.gallery);
  }

  /// Picks one or more prescription pages from the gallery and saves them locally.
  Future<List<String>> pickMultipleFromGallery() async {
    try {
      final List<XFile> pickedList = await _picker.pickMultiImage(
        imageQuality: 85,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      final saved = <String>[];
      for (final picked in pickedList) {
        saved.add(await saveToLocalStorage(picked.path));
      }
      return saved;
    } catch (e) {
      debugPrint('ImageService.pickMultipleFromGallery error: $e');
      rethrow;
    }
  }

  /// Captures a prescription photo with the camera and copies it to permanent app storage.
  Future<String?> captureFromCamera() async {
    return _pickAndPersist(ImageSource.camera);
  }

  Future<String?> _pickAndPersist(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      if (picked == null) return null;

      return await saveToLocalStorage(picked.path);
    } catch (e) {
      debugPrint('ImageService._pickAndPersist error ($source): $e');
      rethrow;
    }
  }

  /// Copies an image file at [sourcePath] into the app's persistent
  /// `prescriptions` directory so OS cache cleanup never deletes it.
  Future<String> saveToLocalStorage(String sourcePath) async {
    final appDir = await getApplicationDocumentsDirectory();
    final prescriptionsDir = Directory('${appDir.path}/prescriptions');
    if (!await prescriptionsDir.exists()) {
      await prescriptionsDir.create(recursive: true);
    }

    final ext = _extractExtension(sourcePath);
    final fileName = 'rx_${_uuid.v4()}$ext';
    final destinationPath = '${prescriptionsDir.path}/$fileName';

    final sourceFile = File(sourcePath);
    await sourceFile.copy(destinationPath);
    return destinationPath;
  }

  /// Safely deletes a locally stored prescription image if it exists.
  Future<void> deleteLocalImage(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      debugPrint('ImageService.deleteLocalImage warning: $e');
    }
  }

  /// Checks synchronously whether the image file at [path] exists.
  bool imageExists(String? path) {
    if (path == null || path.isEmpty) return false;
    return File(path).existsSync();
  }

  String _extractExtension(String path) {
    final dotIndex = path.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex < path.lastIndexOf(Platform.pathSeparator)) {
      return '.jpg';
    }
    final ext = path.substring(dotIndex).toLowerCase();
    if (ext.length > 5) return '.jpg';
    return ext;
  }
}
