import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pharmacare/care/login_memory.dart';
import 'package:pharmacare/care/start.dart';

void main() {
  testWidgets('Cancel keeps session. Confirmation remembers only email.',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    bool? result;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (c) => Scaffold(
                body: TextButton(
                    onPressed: () async {
                      result = await confirmSignOut(c, 'demo@example.invalid');
                    },
                    child: const Text('Open'))))));
    Future<void> press(String t) async {
      await tester.tap(find.text(t));
      await tester.pumpAndSettle();
    }

    await press('Open');
    await press('E-postamı hatırla');
    await press('Vazgeç');
    expect(result, false);
    expect(await LoginMemory.read(), isNull);
    await press('Open');
    await press('E-postamı hatırla');
    await press('Çıkış yap');
    expect(result, true);
    expect(await LoginMemory.read(), 'demo@example.invalid');
    await press('Open');
    await press('E-postamı hatırla');
    await press('Çıkış yap');
    expect(await LoginMemory.read(), isNull);
  });
}
