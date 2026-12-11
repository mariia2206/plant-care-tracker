import 'package:flutter/material.dart';

import 'package:share_plus/share_plus.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'plant_form_screen.dart';

/// Карточка растения: признаки, история поливов и предметное действие.
class PlantCardScreen extends StatefulWidget {
  const PlantCardScreen({super.key, required this.state, required this.plantId});

  final AppState state;
  final int plantId;

  @override
  State<PlantCardScreen> createState() => _PlantCardScreenState();
}

class _PlantCardScreenState extends State<PlantCardScreen> {
  Plant? _plant;
  List<Watering> _waterings = const [];
  bool _isLoading = true;
  bool _isWatering = false;
  bool _isOffline = false;
  DateTime? _fetchedAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final plant = await widget.state.api.fetchPlant(widget.plantId);
      final waterings = await widget.state.api.fetchWaterings(widget.plantId);
      final now = DateTime.now();
      await widget.state.store?.savePlant(widget.state.account!, plant, now);
      if (!mounted) return;
      setState(() {
        _plant = plant;
        _waterings = waterings;
        _isOffline = false;
        _fetchedAt = now;
        _error = null;
      });
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await widget.state.signOut();
        return;
      }
      await _loadSnapshot(error.message);
    } catch (_) {
      await _loadSnapshot('Нет связи с сервером');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadSnapshot(String message) async {
    final cached = await widget.state.store?.readPlant(widget.state.account!, widget.plantId);
    final fetchedAt = await widget.state.store?.fetchedAt(widget.state.account!);
    if (!mounted) return;
    setState(() {
      _isOffline = cached != null;
      _fetchedAt = fetchedAt;
      _plant = cached ?? _plant;
      _error = cached == null ? message : null;
    });
  }

  Future<void> _water() async {
    final plant = _plant;
    if (plant == null || _isWatering) return;
    setState(() => _isWatering = true);
    try {
      await widget.state.api.addWatering(plant.id);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Полив записан')));
    } on ApiException catch (error) {
      if (!mounted) return;
      final hint = error.daysLeft != null
          ? '${error.message}. Осталось дней: ${error.daysLeft}.'
          : error.message;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hint)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Не удалось сохранить полив')));
    } finally {
      if (mounted) setState(() => _isWatering = false);
    }
  }

  Future<void> _share() async {
    final plant = _plant;
    if (plant == null) return;
    // В системное действие уходят только публичные поля карточки.
    final text = [
      plant.name,
      if (plant.species != null) plant.species!,
      'Полив раз в ${plant.wateringIntervalDays} дн.',
      if (plant.nextWateringAt != null) 'Следующий полив: ${_formatDate(plant.nextWateringAt!)}',
    ].join('\n');
    await Share.share(text, subject: plant.name);
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить растение?'),
        content: const Text('История поливов тоже будет удалена.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Удалить')),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await widget.state.api.deletePlant(widget.plantId);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final plant = _plant;
    return Scaffold(
      appBar: AppBar(
        title: Text(plant?.name ?? 'Растение'),
        actions: [
          if (plant != null)
            IconButton(
              key: const Key('share-plant'),
              tooltip: 'Поделиться',
              icon: const Icon(Icons.share),
              onPressed: _isOffline ? null : _share,
            ),
          if (plant != null)
            IconButton(
              key: const Key('edit-plant'),
              tooltip: 'Изменить',
              icon: const Icon(Icons.edit),
              onPressed: _isOffline
                  ? null
                  : () async {
                      final changed = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                          builder: (_) => PlantFormScreen(state: widget.state, plant: plant),
                        ),
                      );
                      if (changed == true) await _load();
                    },
            ),
          if (plant != null)
            IconButton(
              key: const Key('delete-plant'),
              tooltip: 'Удалить',
              icon: const Icon(Icons.delete_outline),
              onPressed: _isOffline ? null : _delete,
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Повторить')),
          ],
        ),
      );
    }
    final plant = _plant;
    if (plant == null) return const Center(child: Text('Растение не найдено'));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_isOffline)
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: ListTile(
              leading: const Icon(Icons.wifi_off),
              title: const Text('Показан локальный снимок'),
              subtitle: Text(
                'Обновлён ${_fetchedAt != null ? _formatDate(_fetchedAt!) : 'ранее'}. '
                'Запись изменений заблокирована.',
              ),
            ),
          ),
        const SizedBox(height: 8),
        _InfoRow(label: 'Вид', value: plant.species ?? '—'),
        _InfoRow(label: 'Место', value: plant.location ?? '—'),
        _InfoRow(label: 'Интервал полива', value: '${plant.wateringIntervalDays} дн.'),
        _InfoRow(
          label: 'Последний полив',
          value: plant.lastWateredAt != null ? _formatDate(plant.lastWateredAt!) : 'ещё не поливали',
        ),
        _InfoRow(
          label: 'Следующий полив',
          value: plant.nextWateringAt != null ? _formatDate(plant.nextWateringAt!) : 'можно сейчас',
        ),
        if (plant.notes != null && plant.notes!.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(plant.notes!, style: Theme.of(context).textTheme.bodyMedium),
        ],
        const SizedBox(height: 20),
        FilledButton.icon(
          key: const Key('water-plant'),
          onPressed: (_isOffline || _isWatering) ? null : _water,
          icon: _isWatering
              ? const SizedBox(height: 16, width: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.water_drop),
          label: const Text('Полить'),
        ),
        const SizedBox(height: 24),
        Text('История поливов', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (_waterings.isEmpty)
          const Text('Записей пока нет')
        else
          ..._waterings.map(
            (watering) => ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.opacity),
              title: Text(_formatDate(watering.wateredAt)),
              subtitle: watering.note != null ? Text(watering.note!) : null,
            ),
          ),
      ],
    );
  }
}

String _formatDate(DateTime moment) {
  final local = moment.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(local.day)}.${two(local.month)}.${local.year} ${two(local.hour)}:${two(local.minute)}';
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 160, child: Text(label, style: const TextStyle(color: Colors.black54))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
