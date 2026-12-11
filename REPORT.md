# Отчёт о сборке

Заполняется при сдаче: укажите коммит, из которого получен APK, и ссылку на релиз.

## Коммит и артефакт

| Поле | Значение |
| --- | --- |
| Коммит сборки | `56baf15f6531002763e07cc983cc458b71273809` |
| Ветка | `main` |
| APK | https://github.com/mariia2206/plant-care-tracker/releases/download/v1.0.0/plant-care.apk |
| Проверочный HTTPS-адрес API | https://plant-care-api-22ud.onrender.com |
| OpenAPI | https://plant-care-api-22ud.onrender.com/openapi.json |
| CI | ссылка на последний успешный запуск workflow `ci` |

## Как воспроизвести сборку

```bash
git checkout <SHA>
cd client
flutter pub get
flutter build apk --dart-define=API_BASE_URL=https://<адрес>
```

Сервер поднимается по инструкции из README с чистого клона того же коммита:
`pip install -r requirements.txt`, `alembic upgrade head`, `python seed.py`,
`uvicorn app.main:app`.

## Обычный сценарий

1. Вход `anna / anna12345`.
2. Каталог: 4 растения, поиск «баз» оставляет «Базилик».
3. Карточка «Монстера» → «Полить» → 201, в истории появился полив,
   «Следующий полив» сдвинулся на 10 дней.
4. «Поделиться» открывает системное меню Android с названием и интервалом.

## Пограничный сценарий

1. Вход `boris / boris12345`, карточка «Сансевиерия».
2. Последний полив ровно 14 дней назад, интервал 14 дней → «Полить» даёт 201
   (граница включительно).
3. Повторное нажатие сразу же → 409 `WATERING_TOO_EARLY`, запись не создаётся.

## Проверка правила на сервере

```bash
pytest tests/test_rule.py -v
```

Тест `test_boundary_exactly_interval_is_allowed` фиксирует допустимость границы,
`test_second_watering_too_early_returns_409` — отказ и отсутствие второй записи.

## Проверка миграции

```bash
pytest tests/test_migration.py -v
```

`test_upgrade_preserves_rows_and_backfills_updated_at` создаёт базу версии 0001,
вставляет пользователя, растение и полив, выполняет `upgrade head` и проверяет,
что строки на месте, а `updated_at` заполнен значением `created_at`.

## Что показать на защите

- Путь действия «Полить»: экран карточки → `ApiClient.addWatering` →
  `POST /plants/{id}/waterings` → проверка правила в транзакции → 201/409 →
  обновление карточки и каталога.
- Перезапуск API с той же базой: созданный с устройства полив виден новым
  HTTP-запросом (данные в SQLite на диске).
- Вход вторым аккаунтом: чужие записи недоступны (404).
