import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:exifmodifier/providers/change_filename_provider.dart';

void main() {
  test('ChangeFilenameProvider rename and preview test', () async {
    final sandboxDir = Directory(r'd:\Project\Creation_Date_Changer\test_rename_sandbox');
    if (sandboxDir.existsSync()) {
      sandboxDir.deleteSync(recursive: true);
    }
    sandboxDir.createSync();

    // Copy sample file from test
    final sourceDir = Directory(r'd:\Project\Creation_Date_Changer\test');
    final sampleFiles = sourceDir
        .listSync()
        .whereType<File>()
        .take(3)
        .toList();

    expect(sampleFiles.isNotEmpty, true);

    final copiedFiles = <File>[];
    for (int i = 0; i < sampleFiles.length; i++) {
      final src = sampleFiles[i];
      final dstPath = p.join(sandboxDir.path, p.basename(src.path));
      copiedFiles.add(src.copySync(dstPath));
    }

    final provider = ChangeFilenameProvider();
    provider.addFiles(copiedFiles);
    await provider.previewNames();

    expect(provider.items.length, copiedFiles.length);

    // Test with modified date
    provider.setDateSource(DateSource.modified);
    provider.setFormatMask('TEST_<yyyyMMdd_HHmmss>_[nnnn]');
    await provider.previewNames();

    for (final item in provider.items) {
      expect(item.previewName, isNotNull);
      expect(item.previewName!.startsWith('TEST_'), true);
      expect(item.previewName!.endsWith('0001') || item.previewName!.endsWith('0002') || item.previewName!.endsWith('0003'), true);
    }

    // Apply changes
    await provider.applyChanges();

    for (final item in provider.items) {
      expect(item.isSuccess, true);
      expect(item.isError, false);
      expect(File(item.path).existsSync(), true);
    }

    // Clean up sandbox
    if (sandboxDir.existsSync()) {
      sandboxDir.deleteSync(recursive: true);
    }
  });
}
