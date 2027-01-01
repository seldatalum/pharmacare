import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pharmacare/care/start.dart';
import 'package:pharmacare/care/care.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets(
        'Quick actions remain usable in ${dark ? "dark" : "light"} mode',
        (t) async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      final tapped = <String>[];
      for (final large in [false, true]) {
        await prefs.setBool('care.simple', large);
        await t.pumpWidget(MaterialApp(
            theme: careTheme(dark ? Brightness.dark : Brightness.light),
            home: Scaffold(
                body: MediaQuery(
                    data: MediaQueryData(
                        textScaler: TextScaler.linear(large ? 1.7 : 1)),
                    child: SizedBox(
                        width: large ? 286 : 358,
                        child: QuickActions(
                            add: () => tapped.add('add'),
                            plan: () => tapped.add('plan'),
                            assistant: () => tapped.add('assistant')))))));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        for (final label in ['İlaç ekle', 'Plan ekle', 'Asistan']) {
          final btn = find.widgetWithText(FilledButton, label);
          expect(t.getSize(btn).height, greaterThanOrEqualTo(48));
          await t.tap(btn);
          await t.pumpAndSettle();
        }
        expect(tapped, ['add', 'plan', 'assistant']);
        tapped.clear();
      }
      await t.pumpWidget(
          MaterialApp(home: Scaffold(body: QuickActions(assistant: () {}))));
      expect(find.text('İlaç ekle'), findsNothing);
      expect(find.text('Plan ekle'), findsNothing);
      expect(find.text('Asistan'), findsOneWidget);
    });
  }
}
