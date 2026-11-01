import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:exifmodifier/providers/change_filename_provider.dart';
import 'package:exifmodifier/screens/change_filename_screen.dart';

void main() {
  testWidgets('ChangeFilenameScreen smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ChangeFilenameProvider()),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: ChangeFilenameScreen(),
          ),
        ),
      ),
    );

    expect(find.text('Change Filename'), findsOneWidget);
    expect(find.text('Add Files'), findsOneWidget);
    expect(find.text('Date Source'), findsOneWidget);
  });
}
