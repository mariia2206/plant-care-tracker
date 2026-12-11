import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../models/models.dart';

/// Ошибка API с кодом ответа и предметным кодом правила.
class ApiException implements Exception {
  ApiException(this.status, this.message, {this.code, this.daysLeft});

  final int status;
  final String message;
  final String? code;
  final int? daysLeft;

  bool get isUnauthorized => status == 401;

  @override
  String toString() => message;
}

/// Сетевой клиент. Токен передаётся только в заголовке Authorization.
class ApiClient {
  ApiClient({http.Client? httpClient, String? baseUrl})
      : _http = httpClient ?? http.Client(),
        baseUrl = baseUrl ?? AppConfig.apiBaseUrl;

  final http.Client _http;

  /// Адрес можно менять во время работы: настройка на экране входа.
  String baseUrl;
  String? _token;

  void setToken(String? token) => _token = token;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl$path').replace(queryParameters: query);

  Never _fail(http.Response response) {
    Map<String, dynamic> body = const {};
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) body = decoded;
    } catch (_) {
      // Тело не JSON — показываем общий текст ошибки.
    }
    final message = body['detail'] is String
        ? body['detail'] as String
        : 'Ошибка запроса (${response.statusCode})';
    throw ApiException(
      response.statusCode,
      message,
      code: body['code'] as String?,
      daysLeft: body['days_left'] as int?,
    );
  }

  Future<Session> login(String login, String password) async {
    final response = await _http.post(
      _uri('/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'login': login, 'password': password}),
    );
    if (response.statusCode != 200) _fail(response);
    final session = Session.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
    _token = session.token;
    return session;
  }

  Future<void> logout() async {
    final response = await _http.post(_uri('/auth/logout'), headers: _headers);
    _token = null;
    if (response.statusCode != 204 && response.statusCode != 401) _fail(response);
  }

  Future<PlantPage> fetchPlants({String? query, String? cursor, int limit = 20}) async {
    final response = await _http.get(
      _uri('/plants', {
        'limit': '$limit',
        if (query != null && query.isNotEmpty) 'q': query,
        if (cursor != null) 'cursor': cursor,
      }),
      headers: _headers,
    );
    if (response.statusCode != 200) _fail(response);
    return PlantPage.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
  }

  Future<Plant> fetchPlant(int id) async {
    final response = await _http.get(_uri('/plants/$id'), headers: _headers);
    if (response.statusCode != 200) _fail(response);
    return Plant.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
  }

  Future<Plant> createPlant(Map<String, dynamic> payload) async {
    final response = await _http.post(_uri('/plants'), headers: _headers, body: jsonEncode(payload));
    if (response.statusCode != 201) _fail(response);
    return Plant.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
  }

  Future<Plant> updatePlant(int id, Map<String, dynamic> patch) async {
    final response = await _http.patch(_uri('/plants/$id'), headers: _headers, body: jsonEncode(patch));
    if (response.statusCode != 200) _fail(response);
    return Plant.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
  }

  Future<void> deletePlant(int id) async {
    final response = await _http.delete(_uri('/plants/$id'), headers: _headers);
    if (response.statusCode != 204) _fail(response);
  }

  Future<List<Watering>> fetchWaterings(int id) async {
    final response = await _http.get(_uri('/plants/$id/waterings'), headers: _headers);
    if (response.statusCode != 200) _fail(response);
    final list = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    return list.map((item) => Watering.fromJson(item as Map<String, dynamic>)).toList();
  }

  Future<Watering> addWatering(int id, {DateTime? at, String? note}) async {
    final response = await _http.post(
      _uri('/plants/$id/waterings'),
      headers: _headers,
      body: jsonEncode({
        if (at != null) 'watered_at': at.toIso8601String(),
        if (note != null && note.isNotEmpty) 'note': note,
      }),
    );
    if (response.statusCode != 201) _fail(response);
    return Watering.fromJson(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>);
  }

  void close() => _http.close();
}
