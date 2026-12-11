import 'package:flutter/material.dart';

import '../api/api_client.dart';

/// Экран входа: показывает ожидание и ошибку, не теряет введённые данные.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onLogin,
    this.initialBaseUrl,
    this.onSaveBaseUrl,
  });

  final Future<void> Function(String login, String password) onLogin;
  final String? initialBaseUrl;
  final Future<void> Function(String url)? onSaveBaseUrl;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _loginController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  String? _error;
  bool _showSettings = false;
  String? _baseUrlError;
  late final TextEditingController _baseUrlController;

  @override
  void initState() {
    super.initState();
    _baseUrlController = TextEditingController(text: widget.initialBaseUrl ?? '');
  }

  @override
  void dispose() {
    _baseUrlController.dispose();
    _loginController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _saveBaseUrl() async {
    final value = _baseUrlController.text.trim();
    final uri = Uri.tryParse(value);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https') || uri.host.isEmpty) {
      setState(() => _baseUrlError = 'Укажите адрес вида https://сервер');
      return;
    }
    await widget.onSaveBaseUrl?.call(value);
    if (!mounted) return;
    setState(() {
      _baseUrlError = null;
      _showSettings = false;
    });
  }

  Future<void> _submit() async {
    if (_isLoading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await widget.onLogin(_loginController.text.trim(), _passwordController.text);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.status == 401 ? 'Неверный логин или пароль' : error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Нет связи с сервером. Проверьте адрес API.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Вход')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Уход за растениями', style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 24),
                  TextFormField(
                    key: const Key('login-field'),
                    controller: _loginController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Логин', border: OutlineInputBorder()),
                    validator: (value) =>
                        (value == null || value.trim().isEmpty) ? 'Введите логин' : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const Key('password-field'),
                    controller: _passwordController,
                    obscureText: true,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: const InputDecoration(labelText: 'Пароль', border: OutlineInputBorder()),
                    validator: (value) =>
                        (value == null || value.isEmpty) ? 'Введите пароль' : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      key: const Key('login-error'),
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    key: const Key('login-submit'),
                    onPressed: _isLoading ? null : _submit,
                    child: _isLoading
                        ? const SizedBox(
                            height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Войти'),
                  ),
                  if (widget.onSaveBaseUrl != null) ...[
                    const SizedBox(height: 8),
                    TextButton(
                      key: const Key('toggle-settings'),
                      onPressed: () => setState(() => _showSettings = !_showSettings),
                      child: Text(_showSettings ? 'Скрыть настройки' : 'Адрес сервера'),
                    ),
                    if (_showSettings) ...[
                      TextField(
                        key: const Key('base-url-field'),
                        controller: _baseUrlController,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'Адрес API',
                          hintText: 'https://api.example.org',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      if (_baseUrlError != null) ...[
                        const SizedBox(height: 8),
                        Text(_baseUrlError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                      ],
                      const SizedBox(height: 8),
                      OutlinedButton(
                        key: const Key('save-base-url'),
                        onPressed: _saveBaseUrl,
                        child: const Text('Сохранить адрес'),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
