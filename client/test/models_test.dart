import 'package:flutter_test/flutter_test.dart';
import 'package:plant_care/models/models.dart';

Plant buildPlant({DateTime? next}) => Plant(
      id: 1,
      name: 'Фикус',
      wateringIntervalDays: 7,
      createdAt: DateTime.parse('2026-04-01T08:00:00'),
      updatedAt: DateTime.parse('2026-04-01T08:00:00'),
      nextWateringAt: next,
    );

void main() {
  test('без следующего полива можно поливать сразу', () {
    expect(buildPlant().daysUntilWatering(DateTime.parse('2026-04-10T09:00:00')), 0);
  });

  test('дни до полива округляются вверх', () {
    final plant = buildPlant(next: DateTime.parse('2026-04-10T12:00:00'));
    expect(plant.daysUntilWatering(DateTime.parse('2026-04-10T09:00:00')), 1);
    expect(plant.daysUntilWatering(DateTime.parse('2026-04-11T12:00:00')), 0);
  });

  test('ответ сервера разбирается в модель и обратно', () {
    final plant = Plant.fromJson({
      'id': 3,
      'name': 'Базилик',
      'species': 'Ocimum basilicum',
      'location': null,
      'watering_interval_days': 2,
      'notes': null,
      'created_at': '2026-04-01T08:00:00',
      'updated_at': '2026-04-02T08:00:00',
      'last_watered_at': '2026-04-02T09:00:00',
      'next_watering_at': '2026-04-04T09:00:00',
    });

    expect(plant.species, 'Ocimum basilicum');
    expect(plant.toJson()['watering_interval_days'], 2);
  });
}
