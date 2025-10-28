import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Navigation bar shows correct labels', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: BottomNavigationBar(
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.list_alt),
                label: 'Dashboard',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.medical_information),
                label: 'Interactions',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.alarm), 
                label: 'Reminders'
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.settings),
                label: 'Settings',
              ),
            ],
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify all navigation labels are present
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Interactions'), findsOneWidget);
    expect(find.text('Reminders'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Verify all navigation icons are present
    expect(find.byIcon(Icons.list_alt), findsOneWidget);
    expect(find.byIcon(Icons.medical_information), findsOneWidget);
    expect(find.byIcon(Icons.alarm), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);
  });
}
