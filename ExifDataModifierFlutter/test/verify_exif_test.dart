import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:exifmodifier/providers/change_filename_provider.dart';

void main() {
  test('Verify EXIF date reading on test_cases files', () async {
    final file1 = File(r'd:\Project\Creation_Date_Changer\test_cases\04_Rename_DateTaken_EXIF\Camera_Photo_1.jpg');
    final file2 = File(r'd:\Project\Creation_Date_Changer\test_cases\04_Rename_DateTaken_EXIF\Camera_Photo_2.jpg');
    final fileNoExif = File(r'd:\Project\Creation_Date_Changer\test_cases\04_Rename_DateTaken_EXIF\Screenshot_No_EXIF.png');

    expect(file1.existsSync(), true);
    expect(file2.existsSync(), true);

    final dt1 = await ChangeFilenameProvider.extractExifDate(file1);
    final dt2 = await ChangeFilenameProvider.extractExifDate(file2);
    final dtNo = await ChangeFilenameProvider.extractExifDate(fileNoExif);

    expect(dt1, DateTime(2023, 11, 25, 14, 35, 50));
    expect(dt2, DateTime(2024, 4, 12, 9, 18, 22));
    expect(dtNo, isNull);

    // Test in provider
    final provider = ChangeFilenameProvider();
    provider.addFiles([file1, file2, fileNoExif]);
    provider.setDateSource(DateSource.taken);
    await provider.previewNames();

    expect(provider.items[0].hasDateTaken, true);
    expect(provider.items[0].statusMessage, '(T)');
    expect(provider.items[1].hasDateTaken, true);
    expect(provider.items[1].statusMessage, '(T)');
    expect(provider.items[2].hasDateTaken, false);
    expect(provider.items[2].isError, true);
  });
}
