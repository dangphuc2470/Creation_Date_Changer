import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:exifmodifier/providers/change_date_provider.dart';
import 'package:exifmodifier/utils/date_extractor.dart';

void main() {
  test('DateExtractor parses various filename patterns accurately', () {
    // Pattern 1: Standard spaced format
    final dt1 = DateExtractor.extractDate('Screenshot 2026-10-17 152953.png', '*yyyy-MM-dd*HHmmss*');
    expect(dt1, DateTime(2026, 10, 17, 15, 29, 53));

    // Pattern 2: Underscore format
    final dt2 = DateExtractor.extractDate('Snap_20261018_131518_Untitled.png', '*yyyyMMdd*HHmmss*');
    expect(dt2, DateTime(2026, 10, 18, 13, 15, 18));

    // Pattern 3: Suffix hash
    final dt3 = DateExtractor.extractDate('IMG_20240606_130614_A02BFA00.JPG', '*yyyyMMdd*HHmmss*');
    expect(dt3, DateTime(2024, 6, 6, 13, 6, 14));
  });

  test('ChangeDateProvider ignoreSuffixCount groups hashed filenames together', () {
    final tempDir = Directory.systemTemp.createTempSync('cdc_test_');
    final file1 = File(p.join(tempDir.path, 'IMG_20240606_130614_A02BFA00.JPG'))..writeAsStringSync('dummy');
    final file2 = File(p.join(tempDir.path, 'IMG_20240606_130614_B890CC11.JPG'))..writeAsStringSync('dummy');

    final provider = ChangeDateProvider();
    provider.addFiles([file1, file2]);
    expect(provider.items.length, 2);

    // Apply ignore suffix = 8
    provider.setIgnoreSuffixCount(8);
    expect(provider.ignoreSuffixCount, 8);

    // Both files should have identical detected mask
    expect(provider.items[0].detectedMask, isNotNull);
    expect(provider.items[0].detectedMask, provider.items[1].detectedMask);
    expect(provider.items[0].extractedDate, DateTime(2024, 6, 6, 13, 6, 14));
    expect(provider.items[1].extractedDate, DateTime(2024, 6, 6, 13, 6, 14));

    tempDir.deleteSync(recursive: true);
  });

  test('ChangeDateProvider batch date modification test on real files', () async {
    final sandboxDir = Directory(r'd:\Project\Creation_Date_Changer\test_date_sandbox');
    if (sandboxDir.existsSync()) {
      sandboxDir.deleteSync(recursive: true);
    }
    sandboxDir.createSync();

    // Copy a test file
    final sourceDir = Directory(r'd:\Project\Creation_Date_Changer\test');
    final targetFile = sourceDir
        .listSync()
        .whereType<File>()
        .firstWhere((f) => f.path.contains('Screenshot 2026-10-17 152953'));

    final copied = targetFile.copySync(p.join(sandboxDir.path, p.basename(targetFile.path)));

    final provider = ChangeDateProvider();
    provider.addFiles([copied]);
    expect(provider.items.length, 1);
    expect(provider.items.first.extractedDate, isNotNull);

    final expectedDate = DateTime(2026, 10, 17, 15, 29, 53);
    expect(provider.items.first.extractedDate, expectedDate);

    // Apply changes
    await provider.applyChanges();
    expect(provider.items.first.isSuccess, true);

    // Verify modified time on disk
    final stat = await copied.stat();
    expect(stat.modified.year, 2026);
    expect(stat.modified.month, 10);
    expect(stat.modified.day, 17);
    expect(stat.modified.hour, 15);
    expect(stat.modified.minute, 29);

    // Cleanup
    if (sandboxDir.existsSync()) {
      sandboxDir.deleteSync(recursive: true);
    }
  });
}
