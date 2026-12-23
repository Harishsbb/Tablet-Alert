import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../models/checkup.dart';
import '../models/medicine.dart';
import '../utils/constants.dart';
import '../utils/date_utils.dart';
import 'database_service.dart';
import 'image_service.dart';
import 'notification_service.dart';

/// Summary counts returned after restoring an offline JSON backup.
class BackupRestoreSummary {
  const BackupRestoreSummary({
    required this.medicinesRestored,
    required this.checkupsRestored,
    required this.prescriptionFilesRestored,
  });

  final int medicinesRestored;
  final int checkupsRestored;
  final int prescriptionFilesRestored;
}

/// Handles offline data download/backup, restore, and shareable PDF health
/// report generation (including Mom & Dad's medicines, checkups, and
/// attached image/PDF prescriptions).
class DataTransferService {
  DataTransferService._();

  static final DataTransferService instance = DataTransferService._();

  static final PdfColor _pdfPurple = PdfColor.fromInt(0xFF6A1B9A);
  static final PdfColor _pdfLightPurple = PdfColor.fromInt(0xFFF2EBF9);
  static final PdfColor _pdfBorder = PdfColor.fromInt(0xFFE3D5F2);
  static final PdfColor _pdfTextDark = PdfColor.fromInt(0xFF1F1629);
  static final PdfColor _pdfTextMuted = PdfColor.fromInt(0xFF625673);

  String _dateStamp() => DateFormat('yyyy-MM-dd').format(DateTime.now());

  // ---------------------------------------------------------------------------
  // 1. Offline Data Download / Backup & Restore (JSON)
  // ---------------------------------------------------------------------------

  static const String _pdfBackupPrefix = 'TABLET_ALERT_BACKUP_V1:';
  static const String _pdfBackupSuffix = ':TABLET_ALERT_BACKUP_END';

  /// Serializes Mom & Dad medicines, checkups, and prescription files
  /// (images & inserted PDFs) into UTF-8 JSON bytes.
  Future<Uint8List> buildBackupJsonBytes({
    String? parentFilter,
    bool includePrescriptions = true,
  }) async {
    final db = DatabaseService.instance;
    final parents = parentFilter == null
        ? AppConstants.parents
        : <String>[parentFilter];
    final medicines = parentFilter == null
        ? db.getAllMedicines()
        : db.getMedicinesForParent(parentFilter);
    final checkups = parentFilter == null
        ? db.getAllCheckups()
        : db.getCheckupsForParent(parentFilter);

    final prescriptions = <String, List<Map<String, dynamic>>>{};
    if (includePrescriptions) {
      for (final parent in parents) {
        final encodedPages = <Map<String, dynamic>>[];
        for (final path in db.getParentPrescriptionPaths(parent)) {
          final bytes = await ImageService.instance.readBytes(path);
          if (bytes == null || bytes.isEmpty) continue;
          encodedPages.add({
            'extension': ImageService.extensionFor(path),
            'base64': base64Encode(bytes),
          });
        }
        prescriptions[parent] = encodedPages;
      }
    }

    final payload = <String, dynamic>{
      'version': 1,
      'appName': AppConstants.appName,
      'exportedAt': DateTime.now().toIso8601String(),
      'medicines': medicines.map(_medicineToJson).toList(),
      'checkups': checkups.map(_checkupToJson).toList(),
      'prescriptions': prescriptions,
    };

    const encoder = JsonEncoder.withIndent('  ');
    return Uint8List.fromList(utf8.encode(encoder.convert(payload)));
  }

  /// Extracts embedded Tablet Alert backup JSON bytes from a PDF exported by
  /// this app (or parses legacy Tablet Alert PDF health report tables when
  /// created before metadata embedding), or returns `null` if [pdfBytes] is
  /// an unrelated hospital/prescription PDF.
  Uint8List? extractBackupBytesFromPdf(Uint8List pdfBytes) {
    final content = latin1.decode(pdfBytes, allowInvalid: true);
    final startIdx = content.indexOf(_pdfBackupPrefix);
    if (startIdx != -1) {
      final dataStart = startIdx + _pdfBackupPrefix.length;
      final endIdx = content.indexOf(_pdfBackupSuffix, dataStart);
      if (endIdx != -1 && endIdx > dataStart) {
        final rawBase64 = content
            .substring(dataStart, endIdx)
            .replaceAll(RegExp(r'\s+'), '');
        try {
          return Uint8List.fromList(base64Decode(rawBase64));
        } catch (_) {
          // Fall through to legacy PDF table parser.
        }
      }
    }

    return _extractLegacyReportBackupBytes(pdfBytes);
  }

  /// Fallback parser for Tablet Alert Health & Medicine Report PDFs exported
  /// prior to `TABLET_ALERT_BACKUP_V1` metadata embedding.
  Uint8List? _extractLegacyReportBackupBytes(Uint8List pdfBytes) {
    final decodedStreams = _decodePdfContentStreams(pdfBytes);
    if (decodedStreams.isEmpty) return null;

    final combined = decodedStreams.join('\n');
    if (!combined.contains('Tablet') ||
        (!combined.contains('Schedule') && !combined.contains('Checkups'))) {
      return null;
    }

    final events = <({bool isSection, String value})>[];
    for (final stream in decodedStreams) {
      _collectEventsFromPdfStream(stream, events);
    }
    if (events.isEmpty) return null;

    String currentParent = AppConstants.parentMom;
    String? activeMode;
    final medicines = <Medicine>[];
    final checkups = <Checkup>[];

    int i = 0;
    while (i < events.length) {
      final ev = events[i];
      if (ev.isSection) {
        currentParent = ev.value;
        activeMode = null;
        i++;
        continue;
      }

      if (i + 5 < events.length &&
          !events[i + 1].isSection &&
          !events[i + 2].isSection &&
          !events[i + 3].isSection &&
          !events[i + 4].isSection &&
          !events[i + 5].isSection) {
        final h0 = _normHeader(events[i].value);
        final h1 = _normHeader(events[i + 1].value);
        final h2 = _normHeader(events[i + 2].value);
        final h3 = _normHeader(events[i + 3].value);
        final h4 = _normHeader(events[i + 4].value);
        final h5 = _normHeader(events[i + 5].value);

        if (h0 == 'medicine' &&
            h1 == 'dosage' &&
            h2 == 'timings' &&
            h3 == 'repeat' &&
            h4 == 'duration' &&
            h5 == 'status') {
          activeMode = 'medicine';
          i += 6;
          continue;
        }
      }

      if (i + 3 < events.length &&
          !events[i + 1].isSection &&
          !events[i + 2].isSection &&
          !events[i + 3].isSection) {
        final h0 = _normHeader(events[i].value);
        final h1 = _normHeader(events[i + 1].value);
        final h2 = _normHeader(events[i + 2].value);
        final h3 = _normHeader(events[i + 3].value);

        if (h0 == 'checkup' &&
            h1 == 'doctor/hospital' &&
            h2 == 'appointmentdate&time' &&
            h3 == 'notes') {
          activeMode = 'checkup';
          i += 4;
          continue;
        }
      }

      if (activeMode == 'medicine' &&
          i + 5 < events.length &&
          !events[i + 1].isSection &&
          !events[i + 2].isSection &&
          !events[i + 3].isSection &&
          !events[i + 4].isSection &&
          !events[i + 5].isSection) {
        final med = _parseLegacyMedicineRow(
          parentName: currentParent,
          nameAndNotes: events[i].value,
          dosage: events[i + 1].value,
          timings: events[i + 2].value,
          repeatText: events[i + 3].value,
          durationText: events[i + 4].value,
        );
        if (med != null) {
          medicines.add(med);
          i += 6;
          continue;
        }
      }

      if (activeMode == 'checkup' &&
          i + 3 < events.length &&
          !events[i + 1].isSection &&
          !events[i + 2].isSection &&
          !events[i + 3].isSection) {
        final chk = _parseLegacyCheckupRow(
          parentName: currentParent,
          title: events[i].value,
          doctorOrHospital: events[i + 1].value,
          dateTimeText: events[i + 2].value,
          notes: events[i + 3].value,
        );
        if (chk != null) {
          checkups.add(chk);
          i += 4;
          continue;
        }
      }

      i++;
    }

    if (medicines.isEmpty && checkups.isEmpty) {
      return null;
    }

    final payload = <String, dynamic>{
      'version': 1,
      'appName': AppConstants.appName,
      'exportedAt': DateTime.now().toIso8601String(),
      'medicines': medicines.map(_medicineToJson).toList(),
      'checkups': checkups.map(_checkupToJson).toList(),
      'prescriptions': <String, dynamic>{},
    };
    return Uint8List.fromList(utf8.encode(jsonEncode(payload)));
  }

  List<String> _decodePdfContentStreams(Uint8List pdfBytes) {
    final result = <String>[];
    final streamMarker = ascii.encode('stream');
    final endStreamMarker = ascii.encode('endstream');

    int pos = 0;
    while (pos < pdfBytes.length) {
      final sIdx = _indexOfBytes(pdfBytes, streamMarker, pos);
      if (sIdx == -1) break;

      int dataStart = sIdx + streamMarker.length;
      if (dataStart < pdfBytes.length && pdfBytes[dataStart] == 0x0D) {
        dataStart++;
      }
      if (dataStart < pdfBytes.length && pdfBytes[dataStart] == 0x0A) {
        dataStart++;
      } else {
        // Must be followed by CRLF or LF to be a PDF stream keyword.
        pos = sIdx + streamMarker.length;
        continue;
      }

      final eIdx = _indexOfBytes(pdfBytes, endStreamMarker, dataStart);
      if (eIdx == -1) break;

      int dataEnd = eIdx;
      if (dataEnd > dataStart && pdfBytes[dataEnd - 1] == 0x0A) {
        dataEnd--;
      }
      if (dataEnd > dataStart && pdfBytes[dataEnd - 1] == 0x0D) {
        dataEnd--;
      }

      final rawSlice = Uint8List.sublistView(pdfBytes, dataStart, dataEnd);
      Uint8List decodedBytes = rawSlice;
      if (rawSlice.length >= 2 && rawSlice[0] == 0x78) {
        try {
          decodedBytes = Uint8List.fromList(
            const ZLibDecoder().decodeBytes(rawSlice),
          );
        } catch (_) {
          decodedBytes = rawSlice;
        }
      }

      final text = latin1.decode(decodedBytes, allowInvalid: true);
      if (text.contains('BT ') && text.contains('TJ')) {
        result.add(text);
      }

      pos = eIdx + endStreamMarker.length;
    }

    return result;
  }

  int _indexOfBytes(Uint8List haystack, List<int> needle, int start) {
    final limit = haystack.length - needle.length;
    for (int i = start; i <= limit; i++) {
      bool matched = true;
      for (int j = 0; j < needle.length; j++) {
        if (haystack[i + j] != needle[j]) {
          matched = false;
          break;
        }
      }
      if (matched) return i;
    }
    return -1;
  }

  void _collectEventsFromPdfStream(
    String stream,
    List<({bool isSection, String value})> events,
  ) {
    int depth = 0;
    bool inCell = false;
    int cellStartDepth = 0;
    final cellTokens = <({double x, double y, String text})>[];
    final looseTokens = <String>[];
    final recentOps = <String>[];

    int i = 0;
    final n = stream.length;

    void flushLooseIfSection() {
      if (looseTokens.isEmpty) return;
      final joined = looseTokens.join(' ');
      if (joined.contains("Mom's Health Schedule") ||
          joined.contains("Mom's Doctor Checkups")) {
        events.add((isSection: true, value: AppConstants.parentMom));
        looseTokens.clear();
      } else if (joined.contains("Dad's Health Schedule") ||
          joined.contains("Dad's Doctor Checkups")) {
        events.add((isSection: true, value: AppConstants.parentDad));
        looseTokens.clear();
      } else if (looseTokens.length > 24) {
        looseTokens.removeRange(0, looseTokens.length - 12);
      }
    }

    void flushCell() {
      if (cellTokens.isEmpty) {
        events.add((isSection: false, value: ''));
        return;
      }
      cellTokens.sort((a, b) {
        if ((b.y - a.y).abs() > 0.5) {
          return b.y.compareTo(a.y);
        }
        return a.x.compareTo(b.x);
      });

      final lines = <String>[];
      double currentY = cellTokens.first.y;
      final currentLineWords = <String>[];

      for (final tok in cellTokens) {
        if ((tok.y - currentY).abs() > 0.5) {
          if (currentLineWords.isNotEmpty) {
            lines.add(currentLineWords.join(' ').trim());
            currentLineWords.clear();
          }
          currentY = tok.y;
        }
        currentLineWords.add(tok.text);
      }
      if (currentLineWords.isNotEmpty) {
        lines.add(currentLineWords.join(' ').trim());
      }

      events.add((
        isSection: false,
        value: lines.where((l) => l.isNotEmpty).join('\n'),
      ));
      cellTokens.clear();
    }

    while (i < n) {
      final ch = stream.codeUnitAt(i);
      // Skip whitespace
      if (ch == 0x20 || ch == 0x0A || ch == 0x0D || ch == 0x09) {
        i++;
        continue;
      }

      // Skip bracket/string literals cleanly so text inside `[(...)]TJ` is not
      // mistaken for PDF path operators like `q` or `Q`.
      if (ch == 0x28 /* '(' */) {
        i = _skipPdfString(stream, i);
        continue;
      }
      if (ch == 0x5B /* '[' */) {
        i = _skipPdfArray(stream, i);
        continue;
      }

      // Read next bare token
      final start = i;
      while (i < n) {
        final c = stream.codeUnitAt(i);
        if (c == 0x20 ||
            c == 0x0A ||
            c == 0x0D ||
            c == 0x09 ||
            c == 0x28 ||
            c == 0x5B) {
          break;
        }
        i++;
      }
      final token = stream.substring(start, i);

      if (token == 'BT') {
        final btEnd = _findBtBlockEnd(stream, i);
        final btBlock = stream.substring(i, btEnd);
        i = btEnd;
        final parsed = _parseBtTextBlock(btBlock);
        if (parsed != null) {
          if (inCell) {
            cellTokens.add(parsed);
          } else {
            looseTokens.add(parsed.text);
            flushLooseIfSection();
          }
        }
        recentOps.clear();
        continue;
      }

      if (token == 'q') {
        depth++;
        recentOps.clear();
        continue;
      }

      if (token == 'Q') {
        if (inCell && depth == cellStartDepth) {
          flushCell();
          inCell = false;
        }
        depth = math.max(0, depth - 1);
        recentOps.clear();
        continue;
      }

      recentOps.add(token);
      if (recentOps.length > 6) {
        recentOps.removeAt(0);
      }

      if (recentOps.length >= 3 &&
          recentOps[recentOps.length - 3] == 're' &&
          recentOps[recentOps.length - 2] == 'W' &&
          recentOps[recentOps.length - 1] == 'n') {
        if (!inCell) {
          inCell = true;
          cellStartDepth = depth;
          cellTokens.clear();
        }
        recentOps.clear();
      }
    }

    if (inCell && cellTokens.isNotEmpty) {
      flushCell();
    }
  }

  int _skipPdfString(String s, int openParenIndex) {
    int i = openParenIndex + 1;
    int nested = 1;
    while (i < s.length && nested > 0) {
      final code = s.codeUnitAt(i);
      if (code == 0x5C /* '\' */) {
        i += 2;
        continue;
      }
      if (code == 0x28 /* '(' */) {
        nested++;
      } else if (code == 0x29 /* ')' */) {
        nested--;
      }
      i++;
    }
    return i;
  }

  int _skipPdfArray(String s, int openBracketIndex) {
    int i = openBracketIndex + 1;
    while (i < s.length) {
      final code = s.codeUnitAt(i);
      if (code == 0x28 /* '(' */) {
        i = _skipPdfString(s, i);
        continue;
      }
      if (code == 0x5D /* ']' */) {
        return i + 1;
      }
      i++;
    }
    return i;
  }

  int _findBtBlockEnd(String stream, int start) {
    int i = start;
    while (i < stream.length) {
      final code = stream.codeUnitAt(i);
      if (code == 0x28) {
        i = _skipPdfString(stream, i);
        continue;
      }
      if (code == 0x5B) {
        i = _skipPdfArray(stream, i);
        continue;
      }
      if (stream.startsWith('ET', i)) {
        final prevOk = i == 0 || stream.codeUnitAt(i - 1) <= 0x20;
        final nextIdx = i + 2;
        final nextOk =
            nextIdx >= stream.length || stream.codeUnitAt(nextIdx) <= 0x20;
        if (prevOk && nextOk) {
          return nextIdx;
        }
      }
      i++;
    }
    return stream.length;
  }

  ({double x, double y, String text})? _parseBtTextBlock(String block) {
    double x = 0;
    double y = 0;
    final tdMatch = RegExp(
      r'(-?\d+(?:\.\d+)?)\s+(-?\d+(?:\.\d+)?)\s+Td\b',
    ).firstMatch(block);
    if (tdMatch != null) {
      x = double.tryParse(tdMatch.group(1)!) ?? 0;
      y = double.tryParse(tdMatch.group(2)!) ?? 0;
    }

    final buffer = StringBuffer();
    int i = 0;
    while (i < block.length) {
      if (block.codeUnitAt(i) == 0x28 /* '(' */) {
        final end = _skipPdfString(block, i);
        if (end > i + 1) {
          buffer.write(_unescapePdfLiteral(block.substring(i + 1, end - 1)));
        }
        i = end;
      } else {
        i++;
      }
    }

    final text = buffer.toString().trim();
    if (text.isEmpty) return null;
    return (x: x, y: y, text: text);
  }

  String _unescapePdfLiteral(String raw) {
    final out = StringBuffer();
    int i = 0;
    while (i < raw.length) {
      if (raw[i] == r'\' && i + 1 < raw.length) {
        final next = raw[i + 1];
        switch (next) {
          case 'n':
            out.write('\n');
            i += 2;
            break;
          case 'r':
            out.write('\r');
            i += 2;
            break;
          case 't':
            out.write('\t');
            i += 2;
            break;
          default:
            out.write(next);
            i += 2;
            break;
        }
      } else {
        out.write(raw[i]);
        i++;
      }
    }
    return out.toString();
  }

  String _normCell(String raw) => raw.replaceAll(RegExp(r'\s+'), ' ').trim();

  String _normHeader(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), '').toLowerCase();

  Medicine? _parseLegacyMedicineRow({
    required String parentName,
    required String nameAndNotes,
    required String dosage,
    required String timings,
    required String repeatText,
    required String durationText,
  }) {
    final nameLines = nameAndNotes
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (nameLines.isEmpty) return null;

    final medName = nameLines.first;
    String? notes;
    if (nameLines.length > 1) {
      final rest = nameLines.sublist(1).join(' ');
      if (rest.startsWith('(') && rest.endsWith(')') && rest.length >= 2) {
        notes = rest.substring(1, rest.length - 1).trim();
      } else {
        notes = rest;
      }
    }

    // Parse Duration: "23 Dec 2026 - 21 Jan 2027" (resilient to cell line wraps)
    final dateFmt = DateFormat('d MMM yyyy');
    final normalizedDuration = _normCell(durationText);
    final dateMatches = RegExp(
      r'\b\d{1,2}\s+[A-Za-z]{3}\s+\d{4}\b',
    ).allMatches(normalizedDuration).toList();
    if (dateMatches.length < 2) return null;
    DateTime startDate;
    DateTime endDate;
    try {
      startDate = AppDateUtils.dateOnly(
        dateFmt.parseStrict(dateMatches[0].group(0)!),
      );
      endDate = AppDateUtils.dateOnly(
        dateFmt.parseStrict(dateMatches[1].group(0)!),
      );
    } catch (_) {
      return null;
    }

    // Parse Timings: e.g. "Morning (8:00 AM)\nEvening (5:00 PM)"
    final timeFmt = DateFormat('h:mm a');
    final slotRegex = RegExp(r'(Morning|Afternoon|Evening|Night)\s*\(([^)]+)\)');
    final slots = <String>[];
    final slotTimes = <String, int>{};

    for (final m in slotRegex.allMatches(_normCell(timings))) {
      final normSlot = Medicine.normalizeSlotName(m.group(1)!);
      if (normSlot == null) continue;
      int minutes = AppConstants.defaultSlotMinutes[normSlot] ?? 480;
      try {
        final parsedTime = timeFmt.parseStrict(_normCell(m.group(2)!));
        minutes = parsedTime.hour * 60 + parsedTime.minute;
      } catch (_) {}
      if (!slots.contains(normSlot)) {
        slots.add(normSlot);
      }
      slotTimes[normSlot] = minutes;
    }

    if (slots.isEmpty) {
      slots.add(AppConstants.slotMorning);
      slotTimes[AppConstants.slotMorning] =
          AppConstants.defaultSlotMinutes[AppConstants.slotMorning]!;
    }

    // Parse Repeat: "Daily", "Weekly (Mon)", "Mon, Wed, Fri"
    String repeatFreq = AppConstants.freqDaily;
    final customDays = <int>[];
    final trimmedRepeat = _normCell(repeatText);
    const weekdayMap = {
      'Mon': DateTime.monday,
      'Tue': DateTime.tuesday,
      'Wed': DateTime.wednesday,
      'Thu': DateTime.thursday,
      'Fri': DateTime.friday,
      'Sat': DateTime.saturday,
      'Sun': DateTime.sunday,
    };
    if (trimmedRepeat.startsWith('Weekly')) {
      repeatFreq = AppConstants.freqWeekly;
      weekdayMap.forEach((abbr, dayNum) {
        if (trimmedRepeat.contains(abbr)) {
          customDays.add(dayNum);
        }
      });
    } else if (trimmedRepeat != 'Daily') {
      repeatFreq = AppConstants.freqCustom;
      for (final part in trimmedRepeat.split(',')) {
        final dayNum = weekdayMap[part.trim()];
        if (dayNum != null && !customDays.contains(dayNum)) {
          customDays.add(dayNum);
        }
      }
    }

    final firstMins = slotTimes[slots.first] ?? 480;
    final slug = medName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final id =
        'pdf_${parentName.toLowerCase()}_${slug.isEmpty ? 'med' : slug}_'
        '${startDate.toIso8601String().substring(0, 10)}';

    return Medicine(
      id: id,
      parentName: parentName,
      medicineName: medName,
      dosage: dosage.trim().isEmpty ? '1 Tablet' : dosage.trim(),
      hour: firstMins ~/ 60,
      minute: firstMins % 60,
      repeatFrequency: repeatFreq,
      customDays: customDays,
      startDate: startDate,
      endDate: endDate,
      notes: (notes == null || notes.isEmpty) ? null : notes,
      timeSlots: slots,
      slotTimes: slotTimes,
    );
  }

  Checkup? _parseLegacyCheckupRow({
    required String parentName,
    required String title,
    required String doctorOrHospital,
    required String dateTimeText,
    required String notes,
  }) {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return null;

    DateTime appointmentDateTime;
    try {
      appointmentDateTime = DateFormat(
        'd MMM yyyy \'at\' h:mm a',
      ).parseStrict(_normCell(dateTimeText));
    } catch (_) {
      return null;
    }

    final cleanNotes = notes.trim();
    final slug = cleanTitle
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final id =
        'pdf_chk_${parentName.toLowerCase()}_${slug.isEmpty ? 'chk' : slug}_'
        '${appointmentDateTime.millisecondsSinceEpoch}';

    return Checkup(
      id: id,
      parentName: parentName,
      checkupTitle: cleanTitle,
      doctorOrHospital: doctorOrHospital.trim(),
      appointmentDateTime: appointmentDateTime,
      notes: (cleanNotes.isEmpty || cleanNotes == '-') ? null : cleanNotes,
    );
  }

  /// Opens the Android Save-As dialog so the user can download the full
  /// offline backup JSON file into Downloads or any folder.
  Future<Uri?> downloadBackup() async {
    final bytes = await buildBackupJsonBytes();
    final fileName = 'tablet_alert_backup_${_dateStamp()}.json';
    return FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: 'application/json',
      dialogTitle: 'Download Tablet Alert Backup',
    );
  }

  /// Shares the full offline backup JSON file via native Share sheet (or browser download/share on Web).
  Future<void> shareBackup() async {
    final bytes = await buildBackupJsonBytes();
    final fileName = 'tablet_alert_backup_${_dateStamp()}.json';
    if (kIsWeb) {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              name: fileName,
              mimeType: 'application/json',
            ),
          ],
          subject: 'Tablet Alert Offline Backup',
          text: 'Mom & Dad Health Reminder offline data backup ($fileName).',
        ),
      );
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/$fileName');
    await tempFile.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(tempFile.path)],
        subject: 'Tablet Alert Offline Backup',
        text: 'Mom & Dad Health Reminder offline data backup ($fileName).',
      ),
    );
  }

  /// Prompts the user to pick a `.json` or `.pdf` Tablet Alert backup file
  /// and restores all medicines, checkups, and prescriptions.
  Future<BackupRestoreSummary?> restoreBackupFromPicker() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['json', 'pdf'],
      dialogTitle: 'Select Tablet Alert Backup (.json or .pdf)',
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    final isPdf =
        picked.name.toLowerCase().endsWith('.pdf') ||
        (bytes.length >= 4 &&
            bytes[0] == 0x25 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x44 &&
            bytes[3] == 0x46);

    if (isPdf) {
      final embeddedJson = extractBackupBytesFromPdf(bytes);
      if (embeddedJson == null) {
        throw const FormatException(
          'This PDF does not contain Tablet Alert medicine/checkup backup data.',
        );
      }
      return restoreFromBackupBytes(embeddedJson);
    }

    return restoreFromBackupBytes(bytes);
  }

  /// Restores medicines, checkups, and prescription files from [bytes].
  /// Pass [savePrescriptionBytes] in tests to avoid `path_provider` calls.
  Future<BackupRestoreSummary> restoreFromBackupBytes(
    Uint8List bytes, {
    bool rescheduleNotifications = true,
    Future<String> Function(Uint8List data, String ext)? savePrescriptionBytes,
  }) async {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup file format.');
    }

    final db = DatabaseService.instance;
    final rawMedicines = (decoded['medicines'] as List?) ?? const [];
    final rawCheckups = (decoded['checkups'] as List?) ?? const [];
    final rawPrescriptions =
        (decoded['prescriptions'] as Map?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};

    int medCount = 0;
    for (final item in rawMedicines) {
      if (item is Map) {
        final med = _medicineFromJson(item.cast<String, dynamic>());
        await db.saveMedicine(med);
        medCount++;
      }
    }

    int checkupCount = 0;
    for (final item in rawCheckups) {
      if (item is Map) {
        final checkup = _checkupFromJson(item.cast<String, dynamic>());
        await db.saveCheckup(checkup);
        checkupCount++;
      }
    }

    int rxCount = 0;
    final saveFn =
        savePrescriptionBytes ??
        (Uint8List data, String ext) =>
            ImageService.instance.saveBytesToLocalStorage(data, ext);

    for (final parent in AppConstants.parents) {
      final list = rawPrescriptions[parent];
      if (list is List && list.isNotEmpty) {
        final restoredPaths = <String>[];
        for (final entry in list) {
          if (entry is Map) {
            final base64Str = entry['base64'] as String?;
            final ext = (entry['extension'] as String?) ?? '.jpg';
            if (base64Str != null && base64Str.isNotEmpty) {
              final rxBytes = base64Decode(base64Str);
              final savedPath = await saveFn(rxBytes, ext);
              restoredPaths.add(savedPath);
              rxCount++;
            }
          }
        }
        if (restoredPaths.isNotEmpty) {
          // Delete replaced old files for this parent cleanly.
          final oldPaths = db.getParentPrescriptionPaths(parent);
          await db.setParentPrescriptionPaths(parent, restoredPaths);
          for (final oldPath in oldPaths) {
            if (!restoredPaths.contains(oldPath)) {
              await ImageService.instance.deleteLocalImage(oldPath);
            }
          }
        }
      }
    }

    if (rescheduleNotifications) {
      await NotificationService.instance.rescheduleAllNotifications(
        medicines: db.getAllMedicines(),
        checkups: db.getAllCheckups(),
      );
    }

    return BackupRestoreSummary(
      medicinesRestored: medCount,
      checkupsRestored: checkupCount,
      prescriptionFilesRestored: rxCount,
    );
  }

  // ---------------------------------------------------------------------------
  // 2. Shareable & Downloadable PDF Health Report (with Prescriptions)
  // ---------------------------------------------------------------------------

  /// Generates a multi-page PDF health report for [parentFilter] (or both
  /// Mom and Dad when [parentFilter] is null), embedding medicines, checkups,
  /// and attached image/PDF prescriptions.
  Future<Uint8List> buildHealthReportPdfBytes({
    String? parentFilter,
    bool includePrescriptions = true,
  }) async {
    final db = DatabaseService.instance;
    final now = DateTime.now();
    final today = AppDateUtils.dateOnly(now);
    final parents = parentFilter == null
        ? AppConstants.parents
        : <String>[parentFilter];

    final embeddedJsonBytes = await buildBackupJsonBytes(
      parentFilter: parentFilter,
      includePrescriptions: includePrescriptions,
    );
    final embeddedKeyword =
        '$_pdfBackupPrefix${base64Encode(embeddedJsonBytes)}$_pdfBackupSuffix';

    final doc = pw.Document(
      title: 'Tablet Alert - Mom & Dad Health Report',
      author: AppConstants.appName,
      keywords: embeddedKeyword,
    );

    final sections = <pw.Widget>[
      pw.Container(
        width: double.infinity,
        padding: const pw.EdgeInsets.all(16),
        decoration: pw.BoxDecoration(
          color: _pdfPurple,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              '${AppConstants.appName} - Health & Medicine Report',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Generated on ${AppDateUtils.formatFullDate(now)}',
              style: const pw.TextStyle(
                color: PdfColors.white,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
      pw.SizedBox(height: 16),
    ];

    final embeddedRxPages = <({String parent, int pageNum, Uint8List pngBytes})>[];

    for (final parent in parents) {
      final medicines = db.getMedicinesForParent(parent);
      final checkups = db.getCheckupsForParent(parent);
      final slotCounts = db.getSlotTabletCountsForParent(parent, date: today);

      sections.add(
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: pw.BoxDecoration(
            color: _pdfLightPurple,
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                "$parent's Health Schedule",
                style: pw.TextStyle(
                  fontSize: 15,
                  fontWeight: pw.FontWeight.bold,
                  color: _pdfPurple,
                ),
              ),
              pw.Text(
                'Morning: ${slotCounts[AppConstants.slotMorning] ?? 0}  |  '
                'Evening: ${slotCounts[AppConstants.slotAfternoon] ?? 0}  |  '
                'Night: ${slotCounts[AppConstants.slotNight] ?? 0}',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                  color: _pdfTextDark,
                ),
              ),
            ],
          ),
        ),
      );
      sections.add(pw.SizedBox(height: 8));

      if (medicines.isEmpty) {
        sections.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 12),
            child: pw.Text(
              'No medicines recorded for $parent.',
              style: pw.TextStyle(fontSize: 11, color: _pdfTextMuted),
            ),
          ),
        );
      } else {
        sections.add(
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
              color: PdfColors.white,
            ),
            headerDecoration: pw.BoxDecoration(color: _pdfPurple),
            cellStyle: pw.TextStyle(fontSize: 9.5, color: _pdfTextDark),
            cellPadding: const pw.EdgeInsets.all(6),
            border: pw.TableBorder.all(color: _pdfBorder, width: 0.6),
            headers: const [
              'Medicine',
              'Dosage',
              'Timings',
              'Repeat',
              'Duration',
              'Status',
            ],
            data: medicines.map((m) {
              final timings = m.effectiveTimeSlots.map((s) {
                final label = s == AppConstants.slotAfternoon ? 'Evening' : s;
                return '$label (${AppDateUtils.formatMinutes(m.minutesForSlot(s))})';
              }).join('\n');
              final duration =
                  '${AppDateUtils.formatShortDate(m.startDate)} - '
                  '${AppDateUtils.formatShortDate(m.endDate)}';
              final status = AppDateUtils.remainingDaysLabel(
                m.endDate,
                fromDate: today,
              );
              return [
                m.notes != null && m.notes!.trim().isNotEmpty
                    ? '${m.medicineName}\n(${m.notes!.trim()})'
                    : m.medicineName,
                m.dosage,
                timings,
                AppDateUtils.formatRepeatSchedule(m),
                duration,
                status,
              ];
            }).toList(),
          ),
        );
        sections.add(pw.SizedBox(height: 12));
      }

      if (checkups.isNotEmpty) {
        sections.add(
          pw.Text(
            "$parent's Doctor Checkups",
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _pdfTextDark,
            ),
          ),
        );
        sections.add(pw.SizedBox(height: 6));
        sections.add(
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
              color: PdfColors.white,
            ),
            headerDecoration: pw.BoxDecoration(color: _pdfPurple),
            cellStyle: pw.TextStyle(fontSize: 9.5, color: _pdfTextDark),
            cellPadding: const pw.EdgeInsets.all(6),
            border: pw.TableBorder.all(color: _pdfBorder, width: 0.6),
            headers: const [
              'Checkup',
              'Doctor / Hospital',
              'Appointment Date & Time',
              'Notes',
            ],
            data: checkups.map((c) {
              return [
                c.checkupTitle,
                c.doctorOrHospital,
                AppDateUtils.formatDateTime(c.appointmentDateTime),
                c.notes ?? '-',
              ];
            }).toList(),
          ),
        );
        sections.add(pw.SizedBox(height: 16));
      }

      if (includePrescriptions) {
        int pageCounter = 1;
        for (final rxPath in db.getParentPrescriptionPaths(parent)) {
          final rxBytes = await ImageService.instance.readBytes(rxPath);
          if (rxBytes == null || rxBytes.isEmpty) continue;
          if (ImageService.isPdfPath(rxPath)) {
            try {
              await for (final raster in Printing.raster(rxBytes, dpi: 130)) {
                final png = await raster.toPng();
                embeddedRxPages.add((
                  parent: parent,
                  pageNum: pageCounter++,
                  pngBytes: png,
                ));
              }
            } catch (e) {
              debugPrint('DataTransferService PDF raster skip ($rxPath): $e');
            }
          } else {
            embeddedRxPages.add((
              parent: parent,
              pageNum: pageCounter++,
              pngBytes: rxBytes,
            ));
          }
        }
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (_) => sections,
      ),
    );

    for (final rx in embeddedRxPages) {
      try {
        final memImage = pw.MemoryImage(rx.pngBytes);
        doc.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(24),
            build: (_) => pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  "${rx.parent}'s Prescription - Page ${rx.pageNum}",
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                    color: _pdfPurple,
                  ),
                ),
                pw.SizedBox(height: 10),
                pw.Expanded(
                  child: pw.Center(
                    child: pw.Image(memImage, fit: pw.BoxFit.contain),
                  ),
                ),
              ],
            ),
          ),
        );
      } catch (e) {
        debugPrint('DataTransferService skip invalid rx image: $e');
      }
    }

    return doc.save();
  }

  /// Saves the generated PDF health report to the user's chosen Downloads
  /// folder via Android's native Save-As picker.
  Future<Uri?> downloadPdfReport({String? parentFilter}) async {
    final bytes = await buildHealthReportPdfBytes(parentFilter: parentFilter);
    final suffix = parentFilter == null ? 'all' : parentFilter.toLowerCase();
    final fileName = 'tablet_alert_${suffix}_${_dateStamp()}.pdf';
    return FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: 'application/pdf',
      dialogTitle: 'Download Health Report PDF',
    );
  }

  /// Shares the generated PDF health report via WhatsApp, Email, Drive, etc.
  Future<void> sharePdfReport({String? parentFilter}) async {
    final bytes = await buildHealthReportPdfBytes(parentFilter: parentFilter);
    final suffix = parentFilter == null ? 'all' : parentFilter.toLowerCase();
    final fileName = 'tablet_alert_${suffix}_${_dateStamp()}.pdf';

    if (kIsWeb) {
      await Printing.sharePdf(bytes: bytes, filename: fileName);
      return;
    }

    final tempDir = await getTemporaryDirectory();
    final tempFile = File('${tempDir.path}/$fileName');
    await tempFile.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(tempFile.path)],
        subject: 'Tablet Alert - Health Report (PDF)',
        text: parentFilter == null
            ? 'Mom & Dad medicine schedule, checkups, and prescriptions (PDF).'
            : "$parentFilter's medicine schedule, checkups, and prescriptions (PDF).",
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // JSON mappers
  // ---------------------------------------------------------------------------

  Map<String, dynamic> _medicineToJson(Medicine m) => {
    'id': m.id,
    'parentName': m.parentName,
    'medicineName': m.medicineName,
    'dosage': m.dosage,
    'hour': m.hour,
    'minute': m.minute,
    'repeatFrequency': m.repeatFrequency,
    'customDays': m.customDays,
    'startDate': m.startDate.toIso8601String(),
    'endDate': m.endDate.toIso8601String(),
    'notes': m.notes,
    'isActive': m.isActive,
    'createdAt': m.createdAt.toIso8601String(),
    'timeSlots': m.effectiveTimeSlots,
    'slotTimes': m.slotTimes,
  };

  Medicine _medicineFromJson(Map<String, dynamic> map) {
    final hour = (map['hour'] as num?)?.toInt() ?? 8;
    final minute = (map['minute'] as num?)?.toInt() ?? 0;

    final rawSlots = (map['timeSlots'] as List?)
        ?.map((e) => Medicine.normalizeSlotName(e.toString()))
        .whereType<String>()
        .toSet()
        .toList();

    final normalizedSlotTimes = <String, int>{};
    final rawSlotTimes = map['slotTimes'];
    if (rawSlotTimes is Map) {
      rawSlotTimes.forEach((k, v) {
        final normKey = Medicine.normalizeSlotName(k.toString());
        if (normKey != null && v is num) {
          normalizedSlotTimes[normKey] = v.toInt();
        }
      });
    }

    final effectiveSlots = (rawSlots != null && rawSlots.isNotEmpty)
        ? rawSlots
        : <String>[
            if (hour < 12)
              AppConstants.slotMorning
            else if (hour < 17)
              AppConstants.slotAfternoon
            else
              AppConstants.slotNight,
          ];

    for (final slot in effectiveSlots) {
      normalizedSlotTimes.putIfAbsent(
        slot,
        () => effectiveSlots.length == 1
            ? (hour * 60 + minute)
            : (AppConstants.defaultSlotMinutes[slot] ?? 480),
      );
    }

    final firstMins = normalizedSlotTimes[effectiveSlots.first] ?? (hour * 60 + minute);

    return Medicine(
      id: map['id'] as String,
      parentName: map['parentName'] as String,
      medicineName: map['medicineName'] as String,
      dosage: map['dosage'] as String,
      hour: firstMins ~/ 60,
      minute: firstMins % 60,
      repeatFrequency: (map['repeatFrequency'] as String?) ?? AppConstants.freqDaily,
      customDays:
          (map['customDays'] as List?)?.map((e) => (e as num).toInt()).toList() ??
          <int>[],
      startDate: AppDateUtils.dateOnly(
        DateTime.parse(map['startDate'] as String).toLocal(),
      ),
      endDate: AppDateUtils.dateOnly(
        DateTime.parse(map['endDate'] as String).toLocal(),
      ),
      notes: map['notes'] as String?,
      isActive: (map['isActive'] as bool?) ?? true,
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'] as String).toLocal()
          : null,
      timeSlots: effectiveSlots,
      slotTimes: normalizedSlotTimes,
    );
  }

  Map<String, dynamic> _checkupToJson(Checkup c) => {
    'id': c.id,
    'parentName': c.parentName,
    'checkupTitle': c.checkupTitle,
    'doctorOrHospital': c.doctorOrHospital,
    'appointmentDateTime': c.appointmentDateTime.toIso8601String(),
    'notes': c.notes,
    'createdAt': c.createdAt.toIso8601String(),
  };

  Checkup _checkupFromJson(Map<String, dynamic> map) => Checkup(
    id: map['id'] as String,
    parentName: map['parentName'] as String,
    checkupTitle: map['checkupTitle'] as String,
    doctorOrHospital: map['doctorOrHospital'] as String,
    appointmentDateTime: DateTime.parse(map['appointmentDateTime'] as String),
    notes: map['notes'] as String?,
    createdAt: map['createdAt'] != null
        ? DateTime.parse(map['createdAt'] as String)
        : null,
  );
}
