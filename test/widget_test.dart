import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:salon/screens/splash_screen.dart';

void main() {
  testWidgets('splash affiche la marque et le statut', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SplashScreen(status: 'Météo…')),
    );
    expect(find.text('salon Benjamin'), findsOneWidget);
    expect(find.text('Météo…'), findsOneWidget);
  });
}
