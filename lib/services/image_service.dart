import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

/// Handles selecting, capturing, persisting, reading, and deleting
/// prescription images and inserted PDF documents across both Android
/// (local `prescriptions/` storage) and Web (self-contained `data:` URIs).
class ImageService {
  ImageService._();

  static final ImageService instance = ImageService._();

  final ImagePicker _picker = ImagePicker();
  final Uuid _uuid = const Uuid();

  /// Returns true when [path] is an inline `data:` URI (used on Web).
  static bool isDataUri(String? path) {
    if (path == null || path.isEmpty) return false;
    return path.startsWith('data:');
  }

  /// Returns true when [path] points to a PDF document (file path or data URI).
  static bool isPdfPath(String? path) {
    if (path == null || path.isEmpty) return false;
    final lower = path.toLowerCase();
    return lower.endsWith('.pdf') || lower.startsWith('data:application/pdf');
  }

  /// Decodes raw bytes from an inline `data:` URI.
  static Uint8List? decodeDataUri(String? dataUri) {
    if (!isDataUri(dataUri)) return null;
    final commaIdx = dataUri!.indexOf(',');
    if (commaIdx == -1 || commaIdx + 1 >= dataUri.length) return null;
    try {
      return base64Decode(dataUri.substring(commaIdx + 1));
    } catch (_) {
      return null;
    }
  }

  /// Returns file extension (e.g. `.pdf` or `.jpg`) from a path or `data:` URI.
  static String extensionFor(String path) {
    if (isDataUri(path)) {
      if (path.startsWith('data:application/pdf')) return '.pdf';
      if (path.startsWith('data:image/png')) return '.png';
      return '.jpg';
    }
    final dot = path.lastIndexOf('.');
    if (dot != -1 && path.length - dot <= 5) {
      return path.substring(dot).toLowerCase();
    }
    return '.jpg';
  }

  /// Picks an image from the device gallery and stores it persistently.
  Future<String?> pickFromGallery() async {
    return _pickAndPersist(ImageSource.gallery);
  }

  /// Picks one or more prescription pages from the gallery and saves them.
  Future<List<String>> pickMultipleFromGallery() async {
    try {
      final List<XFile> pickedList = await _picker.pickMultiImage(
        imageQuality: 85,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      final saved = <String>[];
      for (final picked in pickedList) {
        if (kIsWeb) {
          final bytes = await picked.readAsBytes();
          saved.add(await saveBytesToLocalStorage(bytes, _extFromName(picked.name)));
        } else {
          saved.add(await saveToLocalStorage(picked.path));
        }
      }
      return saved;
    } catch (e) {
      debugPrint('ImageService.pickMultipleFromGallery error: $e');
      rethrow;
    }
  }

  /// Captures a prescription photo with the camera and stores it persistently.
  Future<String?> captureFromCamera() async {
    return _pickAndPersist(ImageSource.camera);
  }

  /// Picks a PDF prescription document from the device and returns both its
  /// raw [bytes] and its persisted local path / data URI.
  Future<({Uint8List bytes, String savedPath})?> pickPdfPrescriptionWithBytes() async {
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        dialogTitle: 'Select Prescription or Backup PDF',
      );
      if (picked == null) return null;

      final bytes = await picked.readAsBytes();
      final savedPath = await saveBytesToLocalStorage(bytes, '.pdf');
      return (bytes: bytes, savedPath: savedPath);
    } catch (e) {
      debugPrint('ImageService.pickPdfPrescriptionWithBytes error: $e');
      rethrow;
    }
  }

  /// Picks a PDF prescription document from the device and saves a copy.
  Future<String?> pickPdfPrescription() async {
    final result = await pickPdfPrescriptionWithBytes();
    return result?.savedPath;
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

      if (kIsWeb) {
        final bytes = await picked.readAsBytes();
        return await saveBytesToLocalStorage(bytes, _extFromName(picked.name));
      }
      return await saveToLocalStorage(picked.path);
    } catch (e) {
      debugPrint('ImageService._pickAndPersist error ($source): $e');
      rethrow;
    }
  }

  /// Copies an image file at [sourcePath] into the app's persistent
  /// `prescriptions` directory so OS cache cleanup never deletes it.
  Future<String> saveToLocalStorage(String sourcePath) async {
    if (kIsWeb) {
      if (isDataUri(sourcePath)) return sourcePath;
      throw UnsupportedError('File path copy is unavailable on Web.');
    }
    final prescriptionsDir = await _prescriptionsDirectory();
    final ext = _extractExtension(sourcePath);
    final fileName = 'rx_${_uuid.v4()}$ext';
    final destinationPath = '${prescriptionsDir.path}/$fileName';

    final sourceFile = File(sourcePath);
    await sourceFile.copy(destinationPath);
    return destinationPath;
  }

  /// Saves raw [bytes] with [extension] (e.g. `.pdf` or `.jpg`).
  /// On Android/desktop saves to `prescriptions/`; on Web returns a `data:` URI.
  Future<String> saveBytesToLocalStorage(
    Uint8List bytes,
    String extension,
  ) async {
    final normalizedExt = extension.startsWith('.')
        ? extension.toLowerCase()
        : '.$extension'.toLowerCase();

    if (kIsWeb) {
      final mime = normalizedExt == '.pdf'
          ? 'application/pdf'
          : (normalizedExt == '.png' ? 'image/png' : 'image/jpeg');
      return 'data:$mime;base64,${base64Encode(bytes)}';
    }

    final prescriptionsDir = await _prescriptionsDirectory();
    final fileName = 'rx_${_uuid.v4()}$normalizedExt';
    final destinationPath = '${prescriptionsDir.path}/$fileName';

    final file = File(destinationPath);
    await file.writeAsBytes(bytes, flush: true);
    return destinationPath;
  }

  /// Reads raw bytes from either a `data:` URI or a local file path.
  Future<Uint8List?> readBytes(String? path) async {
    if (path == null || path.isEmpty) return null;
    if (isDataUri(path)) return decodeDataUri(path);
    if (kIsWeb) return null;
    final file = File(path);
    if (!await file.exists()) return null;
    return file.readAsBytes();
  }

  Future<Directory> _prescriptionsDirectory() async {
    final appDir = await getApplicationDocumentsDirectory();
    final prescriptionsDir = Directory('${appDir.path}/prescriptions');
    if (!await prescriptionsDir.exists()) {
      await prescriptionsDir.create(recursive: true);
    }
    return prescriptionsDir;
  }

  /// Safely deletes a locally stored prescription image or PDF if it exists.
  Future<void> deleteLocalImage(String? path) async {
    if (path == null || path.isEmpty || kIsWeb || isDataUri(path)) return;
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (e) {
      debugPrint('ImageService.deleteLocalImage warning: $e');
    }
  }

  /// Checks synchronously whether the file or data URI at [path] is valid.
  bool imageExists(String? path) {
    if (path == null || path.isEmpty) return false;
    if (isDataUri(path)) return decodeDataUri(path) != null;
    if (kIsWeb) return false;
    return File(path).existsSync();
  }

  String _extFromName(String name) {
    final dot = name.lastIndexOf('.');
    if (dot != -1 && name.length - dot <= 5) {
      return name.substring(dot).toLowerCase();
    }
    return '.jpg';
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
