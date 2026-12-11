"""Загрузка демонстрационных данных.

Запуск:  python seed.py
Повторный запуск безопасен: если пользователь уже существует, его данные не дублируются.
"""
from __future__ import annotations

from datetime import timedelta

from sqlalchemy import select

from app.db import SessionLocal, engine
from app.models import Base, Plant, User, Watering, utcnow
from app.security import hash_password

DEMO_USERS = {
    "anna": {
        "password": "anna12345",
        "plants": [
            {"name": "Фикус", "species": "Ficus elastica", "location": "Гостиная", "watering_interval_days": 7,
             "notes": "Поливать отстоянной водой", "watered_days_ago": [5, 12]},
            {"name": "Базилик", "species": "Ocimum basilicum", "location": "Кухня", "watering_interval_days": 2,
             "notes": "Любит солнце", "watered_days_ago": [1]},
            {"name": "Кактус", "species": "Echinopsis", "location": "Спальня", "watering_interval_days": 21,
             "notes": "Зимой почти не поливать", "watered_days_ago": [10]},
            {"name": "Монстера", "species": "Monstera deliciosa", "location": "Гостиная",
             "watering_interval_days": 10, "notes": "Опрыскивать листья", "watered_days_ago": []},
        ],
    },
    "boris": {
        "password": "boris12345",
        "plants": [
            {"name": "Орхидея", "species": "Phalaenopsis", "location": "Подоконник", "watering_interval_days": 10,
             "notes": "", "watered_days_ago": [3]},
            {"name": "Сансевиерия", "species": "Dracaena trifasciata", "location": "Кабинет",
             "watering_interval_days": 14, "notes": "Граница правила: ровно 14 дней", "watered_days_ago": [14]},
            {"name": "Петуния", "species": "Petunia", "location": "Балкон", "watering_interval_days": 3,
             "notes": "", "watered_days_ago": []},
        ],
    },
}


def main() -> None:
    Base.metadata.create_all(engine)
    now = utcnow()

    with SessionLocal() as db:
        for login, payload in DEMO_USERS.items():
            if db.scalar(select(User).where(User.login == login)) is not None:
                print(f"пользователь {login} уже есть — пропускаю")
                continue

            user = User(login=login, password_hash=hash_password(payload["password"]))
            db.add(user)
            db.flush()

            for spec in payload["plants"]:
                plant = Plant(
                    owner_id=user.id,
                    name=spec["name"],
                    species=spec["species"],
                    location=spec["location"],
                    watering_interval_days=spec["watering_interval_days"],
                    notes=spec["notes"] or None,
                )
                db.add(plant)
                db.flush()
                for days in spec["watered_days_ago"]:
                    db.add(Watering(plant_id=plant.id, watered_at=now - timedelta(days=days), note=None))

            print(f"добавлен пользователь {login}: {len(payload['plants'])} растения")

        db.commit()
    print("демо-данные загружены")


if __name__ == "__main__":
    main()
