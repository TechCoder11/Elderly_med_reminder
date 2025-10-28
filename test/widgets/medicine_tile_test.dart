import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:elderly_med_reminder_new/models/medicine.dart';
import 'package:elderly_med_reminder_new/widgets/medicine_tile.dart';

void main() {
  testWidgets('Medicine tile displays medicine information', (WidgetTester tester) async {
    final medicine = Medicine(
      id: 1,
      name: 'Test Medicine',
      dose: '10mg',
      frequency: 'Once daily',
      days: 30,
      phone: '1234567890',
    );

    // Build our widget and trigger a frame.
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: MedicineTile(medicine: medicine),
          ),
        ),
      ),
    );
    
    await tester.pumpAndSettle();

    // Verify that our medicine tile shows the name
    expect(find.text('Test Medicine'), findsOneWidget);
    
    // Verify that our medicine tile shows other information
    expect(find.text('10mg • Once daily\nDays: 30\nContact: 1234567890'), findsOneWidget);
    
    // Verify that the medicine icon is present
    expect(find.byIcon(Icons.medication), findsOneWidget);
  });
}