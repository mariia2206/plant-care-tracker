/// Модели данных клиента. Совпадают с ответами FastAPI.
class Plant {
  Plant({
    required this.id,
    required this.name,
    required this.wateringIntervalDays,
    required this.createdAt,
    required this.updatedAt,
    this.species,
    this.location,
    this.notes,
    this.lastWateredAt,
    this.nextWateringAt,
  });

  final int id;
  final String name;
  final String? species;
  final String? location;
  final int wateringIntervalDays;
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? lastWateredAt;
  final DateTime? nextWateringAt;

  factory Plant.fromJson(Map<String, dynamic> json) {
    DateTime? parse(String? value) => value == null ? null : DateTime.parse(value);
    return Plant(
      id: json['id'] as int,
      name: json['name'] as String,
      species: json['species'] as String?,
      location: json['location'] as String?,
      wateringIntervalDays: json['watering_interval_days'] as int,
      notes: json['notes'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      lastWateredAt: parse(json['last_watered_at'] as String?),
      nextWateringAt: parse(json['next_watering_at'] as String?),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'species': species,
        'location': location,
        'watering_interval_days': wateringIntervalDays,
        'notes': notes,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'last_watered_at': lastWateredAt?.toIso8601String(),
        'next_watering_at': nextWateringAt?.toIso8601String(),
      };

  /// Сколько дней осталось до разрешённого полива (0 — можно поливать).
  int daysUntilWatering(DateTime now) {
    final next = nextWateringAt;
    if (next == null) return 0;
    final diff = next.difference(now);
    return diff.isNegative ? 0 : diff.inHours ~/ 24 + (diff.inHours % 24 > 0 ? 1 : 0);
  }
}

class Watering {
  Watering({
    required this.id,
    required this.plantId,
    required this.wateredAt,
    this.note,
  });

  final int id;
  final int plantId;
  final DateTime wateredAt;
  final String? note;

  factory Watering.fromJson(Map<String, dynamic> json) => Watering(
        id: json['id'] as int,
        plantId: json['plant_id'] as int,
        wateredAt: DateTime.parse(json['watered_at'] as String),
        note: json['note'] as String?,
      );
}

class PlantPage {
  PlantPage({required this.items, this.nextCursor});

  final List<Plant> items;
  final String? nextCursor;

  factory PlantPage.fromJson(Map<String, dynamic> json) => PlantPage(
        items: (json['items'] as List<dynamic>)
            .map((item) => Plant.fromJson(item as Map<String, dynamic>))
            .toList(),
        nextCursor: json['next_cursor'] as String?,
      );
}

class Session {
  Session({required this.token, required this.login, required this.expiresAt});

  final String token;
  final String login;
  final DateTime expiresAt;

  factory Session.fromJson(Map<String, dynamic> json) => Session(
        token: json['access_token'] as String,
        login: (json['user'] as Map<String, dynamic>)['login'] as String,
        expiresAt: DateTime.parse(json['expires_at'] as String),
      );
}
