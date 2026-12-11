import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plant_care/api/api_client.dart';
import 'package:plant_care/ui/login_screen.dart';

void main() {
  testWidgets('пустая форма не отправляется, показываются подсказки', (tester) async {
    var called = false;
    await tester.pumpWidget(MaterialApp(
      home: LoginScreen(onLogin: (_, __) async {
        called = true;
      }),
    ));

    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Введите логин'), findsOneWidget);
    expect(find.text('Введите пароль'), findsOneWidget);
    expect(called, isFalse);
  });

  testWidgets('ошибка 401 показывается на форме и поля сохраняются', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: LoginScreen(onLogin: (_, __) async => throw ApiException(401, 'Неверный логин или пароль')),
    ));

    await tester.enterText(find.byKey(const Key('login-field')), 'anna');
    await tester.enterText(find.byKey(const Key('password-field')), 'wrong');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-error')), findsOneWidget);
    expect(find.text('Неверный логин или пароль'), findsOneWidget);
    expect(find.text('anna'), findsOneWidget);
  });
}
