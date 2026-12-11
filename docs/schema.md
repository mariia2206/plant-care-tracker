# Схема базы данных

```mermaid
erDiagram
    users ||--o{ sessions : "вход"
    users ||--o{ plants : "владеет"
    plants ||--o{ waterings : "история"

    users {
        int id PK
        string login UK
        string password_hash
        datetime created_at
    }
    sessions {
        int id PK
        int user_id FK
        string token_hash UK
        datetime expires_at
        datetime revoked_at
        datetime created_at
    }
    plants {
        int id PK
        int owner_id FK
        string name
        string species
        string location
        int watering_interval_days
        text notes
        datetime created_at
        datetime updated_at
    }
    waterings {
        int id PK
        int plant_id FK
        datetime watered_at
        string note
        datetime created_at
    }
```

## Ограничения

| Таблица | Ключи и ограничения |
| --- | --- |
| `users` | `login` уникален; пароль хранится как PBKDF2-SHA256 (210 000 итераций, соль на пользователя) |
| `sessions` | `token_hash` уникален и индексирован; в базе лежит только SHA-256 токена; `expires_at` и `revoked_at` отсекают недействительные сессии |
| `plants` | `owner_id` → `users.id`, `ON DELETE CASCADE`; `watering_interval_days` от 1 до 90 (проверка Pydantic); индекс `(owner_id, created_at, id)` под курсорную пагинацию |
| `waterings` | `plant_id` → `plants.id`, `ON DELETE CASCADE`; индекс `(plant_id, watered_at)` для правила «последний полив» |

## Удаление

- Растение удаляется владельцем: `DELETE /plants/{id}` → 204, поливы удаляются
  каскадом на уровне БД (`PRAGMA foreign_keys=ON` включается при каждом
  подключении).
- Учётная запись и её сессии удаляются каскадом от `users`.

## Правило и транзакция

1. Владелец определяется по проверенной сессии; чужая запись даёт 404.
2. Строка растения блокируется no-op обновлением `updated_at = updated_at`.
3. В той же транзакции вычисляется `MAX(watered_at)` по поливам растения.
4. Если `now < last + interval`, транзакция откатывается и возвращается 409.
5. Иначе вставляется полив и транзакция фиксируется.

## Миграция v1 → v2

`0001` — исходная схема (без `plants.updated_at`).
`0002` — добавление `plants.updated_at`: старые строки получают `created_at`,
затем колонка становится `NOT NULL` (batch-режим SQLite). Откат удаляет колонку.
