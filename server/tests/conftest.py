"""Общие фикстуры: временная база, клиент API, фабрики пользователей и растений."""
from __future__ import annotations

from collections.abc import Iterator
from dataclasses import dataclass

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
from sqlalchemy.orm import Session, sessionmaker

from app.db import Base, get_db, register_sqlite_features
from app.main import app
from app.models import User
from app.security import hash_password


@dataclass
class Api:
    client: TestClient
    factory: sessionmaker

    def create_user(self, login: str, password: str = "secret123") -> int:
        with self.factory() as db:
            user = User(login=login, password_hash=hash_password(password))
            db.add(user)
            db.commit()
            db.refresh(user)
            return user.id

    def login(self, login: str, password: str = "secret123") -> dict:
        response = self.client.post("/auth/login", json={"login": login, "password": password})
        assert response.status_code == 200, response.text
        return response.json()

    def auth(self, login: str, password: str = "secret123") -> dict[str, str]:
        token = self.login(login, password)["access_token"]
        return {"Authorization": f"Bearer {token}"}

    def create_plant(self, headers: dict[str, str], **overrides) -> dict:
        payload = {"name": "Тестовое растение", "watering_interval_days": 3}
        payload.update(overrides)
        response = self.client.post("/plants", json=payload, headers=headers)
        assert response.status_code == 201, response.text
        return response.json()


@pytest.fixture()
def api(tmp_path) -> Iterator[Api]:
    url = f"sqlite:///{(tmp_path / 'test.db').as_posix()}"
    engine = create_engine(url, connect_args={"check_same_thread": False})
    register_sqlite_features(engine)

    Base.metadata.create_all(engine)
    factory = sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)

    def override_get_db() -> Iterator[Session]:
        db = factory()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = override_get_db
    with TestClient(app) as client:
        yield Api(client=client, factory=factory)
    app.dependency_overrides.clear()
    engine.dispose()

