import 'dart:io';
import 'package:exif/exif.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../utils/file_modifier.dart';

enum DateSource { creation, modified, taken }

class RenameFileItem {
  File file;
  String path;
  String originalName;
  String? previewName;
  bool isError;
  bool isSuccess;
  DateTime? dateTaken;
  bool hasDateTaken;
  DateTime? targetDate;
  String? statusMessage;

  RenameFileItem({
    required this.file,
    required this.path,
    required this.originalName,
    this.previewName,
    this.isError = false,
    this.isSuccess = false,
    this.dateTaken,
    this.hasDateTaken = false,
    this.targetDate,
    this.statusMessage,
  });
}

class ChangeFilenameProvider extends ChangeNotifier {
  List<RenameFileItem> items = [];
  String formatMask = 'IMG_<yyyyMMdd_HHmmss>_[nnnn]';
  DateSource selectedSource = DateSource.creation;
  bool isProcessing = false;
  bool ignoreMissingDateTaken = false;

  void setFormatMask(String mask) {
    formatMask = mask;
    notifyListeners();
  }

  void setDateSource(DateSource source) {
    selectedSource = source;
    notifyListeners();
  }

  void toggleIgnoreMissingDateTaken(bool value) {
    ignoreMissingDateTaken = value;
    notifyListeners();
  }

  void addFiles(List<File> files) {
    for (var file in files) {
      if (!items.any((item) => item.path == file.path)) {
        items.add(RenameFileItem(
          file: file,
          path: file.path,
          originalName: p.basename(file.path),
        ));
      }
    }
    items.sort((a, b) => a.originalName.compareTo(b.originalName));
    previewNames();
  }

  void removeFile(RenameFileItem item) {
    items.remove(item);
    notifyListeners();
  }

  void clearFiles() {
    items.clear();
    notifyListeners();
  }

  static DateTime _getCreationDate(FileStat stat) {
    if (Platform.isWindows) {
      return stat.changed;
    }
    return stat.changed.isBefore(stat.modified) ? stat.changed : stat.modified;
  }

  static Future<DateTime?> extractExifDate(File file) async {
    try {
      final raf = await file.open(mode: FileMode.read);
      final len = await file.length();
      final bytesToRead = len > 262144 ? 262144 : len;
      final bytes = await raf.read(bytesToRead);
      await raf.close();

      final tags = await readExifFromBytes(bytes);
      if (tags.isEmpty) return null;

      final dateTag = tags['EXIF DateTimeOriginal'] ??
          tags['Image DateTime'] ??
          tags['EXIF DateTimeDigitized'] ??
          tags['Image DateTimeOriginal'] ??
          tags['EXIF CreateDate'] ??
          tags['EXIF ModifyDate'];

      if (dateTag == null) return null;

      final raw = dateTag.printable.trim();
      final clean = raw.replaceAll(':', '-');
      final parts = clean.split(' ');
      if (parts.length >= 2) {
        final dateParts = parts[0].split('-');
        final timeParts = parts[1].split('-');
        if (dateParts.length == 3 && timeParts.length >= 3) {
          return DateTime(
            int.parse(dateParts[0]),
            int.parse(dateParts[1]),
            int.parse(dateParts[2]),
            int.parse(timeParts[0]),
            int.parse(timeParts[1]),
            int.parse(timeParts[2].split('.')[0]),
          );
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> previewNames() async {
    int sequence = 1;
    for (var item in items) {
      try {
        final stat = await item.file.stat();

        if (item.dateTaken == null && !item.hasDateTaken) {
          item.dateTaken = await extractExifDate(item.file);
          item.hasDateTaken = item.dateTaken != null;
        }

        DateTime date;
        switch (selectedSource) {
          case DateSource.creation:
            date = _getCreationDate(stat);
            item.targetDate = date;
            item.isError = false;
            item.statusMessage = null;
            break;
          case DateSource.modified:
            date = stat.modified;
            item.targetDate = date;
            item.isError = false;
            item.statusMessage = null;
            break;
          case DateSource.taken:
            if (item.hasDateTaken && item.dateTaken != null) {
              date = item.dateTaken!;
              item.targetDate = date;
              item.isError = false;
              item.statusMessage = '(T)';
            } else {
              date = stat.modified;
              item.targetDate = date;
              item.isError = true;
              item.statusMessage = 'No EXIF Date Taken';
            }
            break;
        }

        item.previewName = _generatePreviewName(formatMask, date, sequence);
        item.isSuccess = false;
        sequence++;
      } catch (e) {
        item.isError = true;
        item.statusMessage = e.toString();
      }
    }
    notifyListeners();
  }

  String _generatePreviewName(String template, DateTime date, int sequenceNum) {
    String newName = template;
    final dateRegex = RegExp(r'<([^>]+)>');
    final match = dateRegex.firstMatch(newName);
    if (match != null) {
      final formatStr = match.group(1)!;
      String dateStr = formatStr
          .replaceAll('yyyy', date.year.toString().padLeft(4, '0'))
          .replaceAll('yy', (date.year % 100).toString().padLeft(2, '0'))
          .replaceAll('MM', date.month.toString().padLeft(2, '0'))
          .replaceAll('dd', date.day.toString().padLeft(2, '0'))
          .replaceAll('HH', date.hour.toString().padLeft(2, '0'))
          .replaceAll('mm', date.minute.toString().padLeft(2, '0'))
          .replaceAll('ss', date.second.toString().padLeft(2, '0'));
      newName = newName.replaceFirst('<$formatStr>', dateStr);
    }

    final seqRegex = RegExp(r'\[(n+)\]');
    final seqMatch = seqRegex.firstMatch(newName);
    if (seqMatch != null) {
      final nString = seqMatch.group(1)!;
      final seqStr = sequenceNum.toString().padLeft(nString.length, '0');
      newName = newName.replaceFirst('[$nString]', seqStr);
    }
    return newName;
  }

  Future<void> applyChanges() async {
    isProcessing = true;
    notifyListeners();

    int sequence = 1;
    for (var item in items) {
      if (item.previewName != null) {
        // If date taken is missing and user chose to ignore, skip this file
        if (selectedSource == DateSource.taken && !item.hasDateTaken && ignoreMissingDateTaken) {
          item.statusMessage = 'Ignored (no EXIF date)';
          sequence++;
          continue;
        }

        final date = item.targetDate ?? (await item.file.stat()).modified;
        final newPath = await FileModifier.changeFilename(item.path, formatMask, date, sequence);

        if (newPath != null) {
          item.isSuccess = true;
          item.isError = false;
          item.path = newPath;
          item.file = File(newPath);
          item.originalName = p.basename(newPath);
          item.statusMessage = 'Renamed';
        } else {
          item.isError = true;
          item.statusMessage = 'Rename failed (file exists or locked)';
        }
        sequence++;
      }
    }

    isProcessing = false;
    notifyListeners();
  }
}

