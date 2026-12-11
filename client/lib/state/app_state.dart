import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/api_client.dart';
import '../data/local_store.dart';


/// Состояние приложения: сессия, клиент API и локальный снимок.
class AppState extends ChangeNotifier {
  AppState({ApiClient? api, this.store}) : api = api ?? ApiClient();

  final ApiClient api;
  LocalStore? store;
  String? account;

  bool get isSignedIn => account != null;

  static const _baseUrlKey = 'base_url';

  Future<void> init() async {
    store = store ?? await LocalStore.open();
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_baseUrlKey);
    if (savedUrl != null && savedUrl.isNotEmpty) {
      api.baseUrl = savedUrl;
    }
    final token = prefs.getString('token');
    final login = prefs.getString('login');
    final expiresRaw = prefs.getString('expires_at');
    if (token != null && login != null && expiresRaw != null) {
      final expiresAt = DateTime.tryParse(expiresRaw);
      if (expiresAt != null && expiresAt.isAfter(DateTime.now().toUtc())) {
        api.setToken(token);
        account = login;
      } else {
        await prefs.clear();
      }
    }
    notifyListeners();
  }

  Future<void> signIn(String login, String password) async {
    final session = await api.login(login, password);
    account = session.login;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', session.token);
    await prefs.setString('login', session.login);
    await prefs.setString('expires_at', session.expiresAt.toIso8601String());
    notifyListeners();
  }

  /// Сохраняет адрес сервера, выбранный пользователем на экране входа.
  Future<void> setBaseUrl(String url) async {
    final normalized = url.trim().replaceAll(RegExp(r'/*$'), '');
    if (normalized.isEmpty) return;
    api.baseUrl = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_baseUrlKey, normalized);
    notifyListeners();
  }

  Future<void> signOut() async {
    final previous = account;
    try {
      await api.logout();
    } catch (_) {
      // Даже если сеть недоступна, локальные данные скрываются.
    }
    api.setToken(null);
    account = null;
    if (previous != null && store != null) {
      await store!.clearAccount(previous);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    api.close();
    super.dispose();
  }
}
