import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plant_care/api/api_client.dart';

void main() {
  test('вход сохраняет токен и логин из ответа сервера', () async {
    final client = ApiClient(
      baseUrl: 'http://test',
      httpClient: MockClient((request) async {
        expect(request.url.path, '/auth/login');
        expect(request.headers['Authorization'], isNull);
        return http.Response(
          jsonEncode({
            'access_token': 'token-1',
            'token_type': 'bearer',
            'expires_at': '2026-05-01T10:00:00',
            'user': {'id': 1, 'login': 'anna'},
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final session = await client.login('anna', 'anna12345');

    expect(session.token, 'token-1');
    expect(session.login, 'anna');
  });

  test('нарушение правила полива приходит как ApiException с кодом', () async {
    final client = ApiClient(
      baseUrl: 'http://test',
      httpClient: MockClient((request) async {
        expect(request.url.path, '/plants/7/waterings');
        // Токен передаётся только в заголовке, не в адресе.
        expect(request.headers['Authorization'], 'Bearer token-1');
        return http.Response(
          jsonEncode({
            'detail': 'Слишком рано',
            'code': 'WATERING_TOO_EARLY',
            'days_left': 4,
            'next_allowed_at': '2026-05-05T10:00:00',
          }),
          409,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    client.setToken('token-1');

    await expectLater(
      client.addWatering(7),
      throwsA(isA<ApiException>()
          .having((e) => e.status, 'status', 409)
          .having((e) => e.code, 'code', 'WATERING_TOO_EARLY')
          .having((e) => e.daysLeft, 'daysLeft', 4)),
    );
  });
}
