import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'plant_card_screen.dart';
import 'plant_form_screen.dart';

/// Каталог растений: поиск, страницы, состояния загрузки и ошибки.
class PlantsScreen extends StatefulWidget {
  const PlantsScreen({super.key, required this.state});

  final AppState state;

  @override
  State<PlantsScreen> createState() => _PlantsScreenState();
}

class _PlantsScreenState extends State<PlantsScreen> {
  final _searchController = TextEditingController();
  final List<Plant> _items = [];
  Timer? _debounce;

  String? _cursor;
  String _query = '';
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _isOffline = false;
  DateTime? _fetchedAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _cursor = null;
    });

    try {
      final page = await widget.state.api.fetchPlants(query: _query);
      final now = DateTime.now();
      await widget.state.store?.savePlants(widget.state.account!, page.items, now);
      if (!mounted) return;
      setState(() {
        _items
          ..clear()
          ..addAll(page.items);
        _cursor = page.nextCursor;
        _isOffline = false;
        _fetchedAt = now;
      });
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await widget.state.signOut();
        if (!mounted) return;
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
    final snapshot = await widget.state.store?.readPlants(widget.state.account!, query: _query);
    final fetchedAt = await widget.state.store?.fetchedAt(widget.state.account!);
    if (!mounted) return;
    setState(() {
      _isOffline = true;
      _fetchedAt = fetchedAt;
      _cursor = null;
      if (snapshot != null && snapshot.isNotEmpty) {
        _items
          ..clear()
          ..addAll(snapshot);
        _error = null;
      } else {
        _error = message;
      }
    });
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || _cursor == null) return;
    setState(() => _isLoadingMore = true);
    try {
      final page = await widget.state.api.fetchPlants(query: _query, cursor: _cursor);
      setState(() {
        _items.addAll(page.items);
        _cursor = page.nextCursor;
      });
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await widget.state.signOut();
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _query = value.trim();
      _reload();
    });
  }

  Future<void> _openCard(Plant plant) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PlantCardScreen(state: widget.state, plantId: plant.id)),
    );
    // Возврат из карточки не сбрасывает фильтр и начинает с первой страницы.
    await _reload();
  }

  Future<void> _openCreate() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => PlantFormScreen(state: widget.state)),
    );
    if (created == true) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Мои растения'),
        actions: [
          IconButton(
            key: const Key('logout-button'),
            tooltip: 'Выйти',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await widget.state.signOut();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add-plant'),
        onPressed: _isOffline ? null : _openCreate,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              key: const Key('plant-search'),
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Поиск по названию или виду',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          if (_isOffline)
            Container(
              width: double.infinity,
              color: Theme.of(context).colorScheme.secondaryContainer,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                'Нет связи. Данные на ${_fetchedAt != null ? _formatTime(_fetchedAt!) : 'неизвестно'}. '
                'Запись изменений недоступна.',
                key: const Key('offline-banner'),
                style: const TextStyle(fontSize: 13),
              ),
            ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(key: Key('plants-loading')));
    }
    if (_error != null) {
      return _ErrorView(message: _error!, onRetry: _reload);
    }
    if (_items.isEmpty) {
      return _EmptyView(query: _query);
    }

    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.separated(
        itemCount: _items.length + (_cursor != null ? 1 : 0),
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          if (index == _items.length) {
            return Padding(
              padding: const EdgeInsets.all(12),
              child: Center(
                child: _isLoadingMore
                    ? const CircularProgressIndicator()
                    : OutlinedButton(onPressed: _loadMore, child: const Text('Загрузить ещё')),
              ),
            );
          }
          final plant = _items[index];
          return ListTile(
            key: Key('plant-tile-${plant.id}'),
            title: Text(plant.name),
            subtitle: Text([
              if (plant.species != null) plant.species!,
              if (plant.location != null) plant.location!,
              'полив раз в ${plant.wateringIntervalDays} дн.',
            ].join(' · ')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openCard(plant),
          );
        },
      ),
    );
  }
}

String _formatTime(DateTime moment) =>
    '${moment.hour.toString().padLeft(2, '0')}:${moment.minute.toString().padLeft(2, '0')}';

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Повторить')),
          ],
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          query.isEmpty ? 'Пока нет растений. Добавьте первое.' : 'По запросу «$query» ничего не найдено.',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
