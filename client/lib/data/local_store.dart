import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

/// Локальный снимок каталога и карточек: чтение при потере связи.
class LocalStore {
  LocalStore._(this._db);

  final Database _db;

  static Future<LocalStore> open() async {
    final path = p.join(await getDatabasesPath(), 'plant_care_snapshot.db');
    final db = await openDatabase(
      path,
      version: 1,
      onCreate: (database, _) async {
        await database.execute('''
          CREATE TABLE snapshot (
            account TEXT NOT NULL,
            plant_id INTEGER NOT NULL,
            payload TEXT NOT NULL,
            fetched_at TEXT NOT NULL,
            PRIMARY KEY (account, plant_id)
          )
        ''');
      },
    );
    return LocalStore._(db);
  }

  Future<void> savePlants(String account, List<Plant> plants, DateTime fetchedAt) async {
    final batch = _db.batch();
    for (final plant in plants) {
      batch.insert(
        'snapshot',
        {
          'account': account,
          'plant_id': plant.id,
          'payload': jsonEncode(plant.toJson()),
          'fetched_at': fetchedAt.toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> savePlant(String account, Plant plant, DateTime fetchedAt) =>
      savePlants(account, [plant], fetchedAt);

  Future<List<Plant>> readPlants(String account, {String? query}) async {
    final rows = await _db.query('snapshot', where: 'account = ?', whereArgs: [account]);
    final plants = rows
        .map((row) => Plant.fromJson(jsonDecode(row['payload'] as String) as Map<String, dynamic>))
        .toList();
    if (query == null || query.isEmpty) return plants;
    final needle = query.toLowerCase();
    return plants
        .where((plant) =>
            plant.name.toLowerCase().contains(needle) ||
            (plant.species?.toLowerCase().contains(needle) ?? false))
        .toList();
  }

  Future<Plant?> readPlant(String account, int id) async {
    final rows = await _db.query(
      'snapshot',
      where: 'account = ? AND plant_id = ?',
      whereArgs: [account, id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Plant.fromJson(jsonDecode(rows.first['payload'] as String) as Map<String, dynamic>);
  }

  Future<DateTime?> fetchedAt(String account) async {
    final rows = await _db.query(
      'snapshot',
      columns: ['fetched_at'],
      where: 'account = ?',
      whereArgs: [account],
      orderBy: 'fetched_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DateTime.parse(rows.first['fetched_at'] as String);
  }

  /// Выход из аккаунта: снимок не должен быть доступен следующей сессии.
  Future<void> clearAccount(String account) async {
    await _db.delete('snapshot', where: 'account = ?', whereArgs: [account]);
  }

  Future<void> close() => _db.close();
}
