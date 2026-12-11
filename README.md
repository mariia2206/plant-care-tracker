# Plant Care — трекер ухода за растениями

Индивидуальный проект по мобильным технологиям: Android-клиент на Flutter,
сервер на FastAPI и реляционная база данных SQLite.

Тема из списка: **Трекер ухода за растениями**.
Две основные сущности: **Растение** (`plants`) и **Полив** (`waterings`).

Предметное правило: полив разрешён, только если с предыдущего полива прошло не
меньше интервала растения (`watering_interval_days`). Иначе сервер возвращает
`409 Conflict` с кодом `WATERING_TOO_EARLY` и числом оставшихся дней.
Проверка и вставка выполняются в одной транзакции, поэтому два одновременных
запроса не создадут два полива.

**Повтор того же запроса** после успешного полива вернёт **отказ 409**, а не
сохранённый ранее результат: правило проекта запрещает второй полив в интервале.

## Готовый APK

Собранная сборка лежит в релизе: [https://github.com/mariia2206/plant-care-tracker/releases/tag/v1.0.0](https://github.com/mariia2206/plant-care-tracker/releases/tag/v1.0.0). Файл `plant-care.apk` —
[скачать](https://github.com/mariia2206/plant-care-tracker/releases/download/v1.0.0/plant-care.apk) (48,6 МБ, Android 7.0+).

Адрес сервера задаётся в самом приложении: на экране входа откройте
**Адрес сервера** и укажите HTTPS-адрес API. Без этого используется значение
по умолчанию (`http://10.0.2.2:8000` — для эмулятора Android).

## Стек и версии

| Компонент | Версия |
| --- | --- |
| Python | 3.11 |
| FastAPI | 0.167.0 |
| SQLAlchemy | 2.1.10 |
| Alembic | 1.20.1 |
| Pydantic | 2.14.4 |
| pytest | 9.0.1 |
| Flutter / Dart | 3.22+ / 3.3+ |
| http, sqflite, shared_preferences, share_plus | 1.2 / 2.3 / 2.2 / 9.0 |

## Структура

```
server/                 FastAPI, модели, миграции, тесты
  app/                  код приложения
    routers/            auth.py, plants.py
  alembic/versions/     0001_initial.py, 0002_plants_updated_at.py
  tests/                pytest: правило, изоляция, пагинация, миграция
  seed.py               демонстрационные данные
client/                 Flutter-приложение
  lib/                  api, data (снимок SQLite), models, state, ui
  test/                 модульные и widget-тесты
docs/schema.md          схема базы и правила удаления
.github/workflows/ci.yml
```

## Запуск сервера с нуля

```bash
cd server
python -m venv .venv
source .venv/bin/activate        # Windows: .venv\Scripts\activate
pip install -r requirements.txt

export DATABASE_URL="sqlite:///$(pwd)/data/app.db"   # Windows: переменная окружения
alembic upgrade head
python seed.py
uvicorn app.main:app --host 0.0.0.0 --port 8000
```

- OpenAPI: `http://127.0.0.1:8000/docs`, спецификация: `/openapi.json`.
- Проверка: `curl http://127.0.0.1:8000/health` → `{"status":"ok"}`.
- Учебные аккаунты: `anna / anna12345` (4 растения) и `boris / boris12345`
  (3 растения). Повторный `python seed.py` не дублирует записи.

### Переменные окружения

| Переменная | Значение по умолчанию |
| --- | --- |
| `DATABASE_URL` | `sqlite:///<server>/data/app.db` |
| `SESSION_TTL_HOURS` | `8` |
| `CORS_ORIGINS` | `*` |

Пример: `.env.example`.

## Проверка по HTTPS

Для сдачи нужен HTTPS-адрес без отключения проверки сертификата. Варианты:

1. Демонстрационный сервер за reverse proxy с сертификатом (например, Caddy
   или nginx + Let's Encrypt).
2. Туннель до локального сервера (ngrok, cloudflared) — адрес выдаётся по HTTPS.

Адрес клиента задаётся при сборке и не хранится в коде:

```bash
flutter build apk --dart-define=API_BASE_URL=https://<ваш-адрес>
```

Для эмулятора Android по умолчанию используется `http://10.0.2.2:8000`
(хост-машина). На реальном устройстве укажите адрес компьютера в локальной сети
или HTTPS-адрес.

Проверочные запросы:

```bash
curl -s https://<ваш-адрес>/health
TOKEN=$(curl -s -X POST https://<ваш-адрес>/auth/login \
  -H 'Content-Type: application/json' \
  -d '{"login":"anna","password":"anna12345"}' | python -c "import sys,json;print(json.load(sys.stdin)['access_token'])")
curl -s https://<ваш-адрес>/plants?limit=5 -H "Authorization: Bearer $TOKEN"
```

## Публикация в интернете (Render)

**Рабочий адрес API:** https://plant-care-api-22ud.onrender.com
OpenAPI: https://plant-care-api-22ud.onrender.com/docs · проверка: https://plant-care-api-22ud.onrender.com/health

Сервис развёрнут из этого репозитория через Blueprint; workflow
`keepalive` пингует `/health` в учебное время, чтобы Render не засыпал.

### Как развернуть заново

Сервер можно держать в облаке бесплатно: HTTPS-адрес постоянный, компьютер
дома не нужен. В репозитории уже подготовлен `render.yaml`.

1. Откройте https://render.com и войдите через GitHub (Sign in with GitHub).
2. New → **Blueprint** → выберите репозиторий `plant-care-tracker` → Apply.
3. Render прочитает `render.yaml` и создаст сервис `plant-care-api`
   (команда сборки — `pip install`, запуск — `bash start.sh`).
4. Дождитесь статуса **Live** и скопируйте адрес вида
   `https://plant-care-api-xxxx.onrender.com`.
5. Проверьте: `https://<адрес>/health` → `{"status":"ok"}`,
   `https://<адрес>/docs` → Swagger.
6. В приложении на экране входа откройте **Адрес сервера**, вставьте этот
   адрес, сохраните и войдите: `anna / anna12345`.

Что важно знать про бесплатный тариф Render:

- сервис засыпает после ~15 минут без запросов; первый запрос после сна
  отвечает 30–60 секунд (приложение покажет ошибку — нажмите «Повторить»);
- диск эфемерный: при перезапуске база создаётся заново, `start.sh` повторно
  применяет миграции и загружает демо-данные; записи, созданные на демонстрации,
  живут до следующего перезапуска;
- для постоянного хранения нужен платный диск Render или внешняя PostgreSQL
  (адрес передаётся в `DATABASE_URL`).

Альтернативы, если Render недоступен: Railway, Koyeb, Fly.io (нужна карта)
или российский хостинг с Docker/Python и HTTPS.

## Клиент (Flutter)

```bash
cd client
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

Экраны: вход → каталог (поиск, подгрузка страниц) → карточка (история поливов,
полив, «Поделиться», изменение, удаление с подтверждением) → форма.

Офлайн: список и карточки сохраняются в SQLite (`snapshot`), при потере связи
показывается время успешного обновления, запись блокируется, есть кнопка
повтора. Ответ 401 переводит на экран входа, снимок предыдущего аккаунта
удаляется при выходе.

### Первая сборка APK

В репозитории нет папки ndroid/ с бинарными файлами Gradle. Один раз создайте её:

```bash
cd client
flutter create --platforms=android .
```

Flutter добавит Android-runner и не тронет lib/ и pubspec.yaml. Затем в
ndroid/app/src/main/AndroidManifest.xml добавьте разрешение на сеть (в release-сборке
его нет по умолчанию):

```xml
<uses-permission android:name="android.permission.INTERNET"/>
```

Для отладочного HTTP на эмуляторе разрешите cleartext только в debug-манифесте
(ndroid/app/src/debug/AndroidManifest.xml, атрибут ndroid:usesCleartextTraffic="true").
В release используйте HTTPS: адрес задаётся через --dart-define, проверка
сертификата не отключается.
## Сценарии проверки

| Сценарий | Шаги | Ожидаемый результат |
| --- | --- | --- |
| Нормальный | Войти как `anna`, открыть «Базилик» (интервал 2 дня), нажать «Полить» | 201, запись в истории, обновились «Последний/Следующий полив» |
| Пограничный | Войти как `boris`, открыть «Сансевиерия» (полив ровно 14 дней назад при интервале 14) | 201: ровно интервал считается допустимым |
| Нарушение правила | Сразу нажать «Полить» повторно | 409, сообщение «Слишком рано», число дней, запись не создаётся |
| Изоляция | Войти как `boris`, запросить растение Анны по ID | 404, данные недоступны |
| Офлайн | Отключить сеть, открыть ранее загруженную карточку | Снимок с временем обновления, кнопки записи неактивны |

## Тесты

```bash
cd server && pytest          # 24 теста: правило, изоляция, пагинация, миграции
cd client && flutter test    # модульные тесты API и моделей + widget-тест входа
```

CI: `.github/workflows/ci.yml` запускает оба набора при push и pull request.

## Миграции

```bash
cd server
alembic upgrade head      # чистая база
alembic downgrade 0001    # откат
```

`0002` добавляет `plants.updated_at` и заполняет его значением `created_at`
для существующих строк, данные и связанные поливы сохраняются (проверяется
тестом `tests/test_migration.py`).

## Ограничения

- APK в репозитории не хранится: соберите его командой
  `flutter build apk --dart-define=API_BASE_URL=...` и приложите к сдаче.
- Правило полива работает по серверному времени UTC; клиент показывает время
  в локальном часовом поясе.
- Для PostgreSQL вместо функции `fold` в поиске используется `lower()`;
  текущая сборка рассчитана на SQLite.
