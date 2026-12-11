/// Адрес API задаётся при сборке:
/// flutter build apk --dart-define=API_BASE_URL=https://api.example.org
/// По умолчанию используется эмулятор: 10.0.2.2 указывает на хост-машину.
class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );
}
