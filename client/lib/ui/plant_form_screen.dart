import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../state/app_state.dart';

/// Форма создания и изменения растения. Черновик сохраняется при ошибке.
class PlantFormScreen extends StatefulWidget {
  const PlantFormScreen({super.key, required this.state, this.plant});

  final AppState state;
  final Plant? plant;

  @override
  State<PlantFormScreen> createState() => _PlantFormScreenState();
}

class _PlantFormScreenState extends State<PlantFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _species;
  late final TextEditingController _location;
  late final TextEditingController _interval;
  late final TextEditingController _notes;

  bool _isSaving = false;
  String? _error;

  bool get _isEdit => widget.plant != null;

  @override
  void initState() {
    super.initState();
    final plant = widget.plant;
    _name = TextEditingController(text: plant?.name ?? '');
    _species = TextEditingController(text: plant?.species ?? '');
    _location = TextEditingController(text: plant?.location ?? '');
    _interval = TextEditingController(text: '${plant?.wateringIntervalDays ?? 7}');
    _notes = TextEditingController(text: plant?.notes ?? '');
  }

  @override
  void dispose() {
    for (final controller in [_name, _species, _location, _interval, _notes]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final payload = <String, dynamic>{
      'name': _name.text.trim(),
      'species': _species.text.trim().isEmpty ? null : _species.text.trim(),
      'location': _location.text.trim().isEmpty ? null : _location.text.trim(),
      'watering_interval_days': int.parse(_interval.text.trim()),
      'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    };

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      if (_isEdit) {
        await widget.state.api.updatePlant(widget.plant!.id, payload);
      } else {
        await widget.state.api.createPlant(payload);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      // Поля не очищаем: пользователь исправляет только проблемное значение.
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Нет связи с сервером');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Изменить растение' : 'Новое растение')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              key: const Key('form-name'),
              controller: _name,
              decoration: const InputDecoration(labelText: 'Название', border: OutlineInputBorder()),
              validator: (value) =>
                  (value == null || value.trim().isEmpty) ? 'Укажите название' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('form-species'),
              controller: _species,
              decoration: const InputDecoration(labelText: 'Вид', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('form-location'),
              controller: _location,
              decoration: const InputDecoration(labelText: 'Место', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('form-interval'),
              controller: _interval,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Интервал полива, дней',
                helperText: 'От 1 до 90 дней',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                final parsed = int.tryParse(value?.trim() ?? '');
                if (parsed == null) return 'Введите целое число';
                if (parsed < 1 || parsed > 90) return 'Допустимо от 1 до 90';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('form-notes'),
              controller: _notes,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Заметки', border: OutlineInputBorder()),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, key: const Key('form-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 20),
            FilledButton(
              key: const Key('form-submit'),
              onPressed: _isSaving ? null : _save,
              child: _isSaving
                  ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_isEdit ? 'Сохранить' : 'Добавить'),
            ),
          ],
        ),
      ),
    );
  }
}
