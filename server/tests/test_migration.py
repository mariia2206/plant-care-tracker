"""Миграция v1 → v2: данные сохраняются, схема доходит до актуальной."""
from __future__ import annotations

import sqlite3
from pathlib import Path

import pytest
from alembic import command
from alembic.config import Config

SERVER_DIR = Path(__file__).resolve().parent.parent


def alembic_config(url: str) -> Config:
    cfg = Config(str(SERVER_DIR / "alembic.ini"))
    cfg.set_main_option("script_location", str(SERVER_DIR / "alembic"))
    return cfg


@pytest.fixture()
def db_path(tmp_path, monkeypatch) -> Path:
    path = tmp_path / "migration.db"
    monkeypatch.setenv("DATABASE_URL", f"sqlite:///{path.as_posix()}")
    return path


def test_upgrade_preserves_rows_and_backfills_updated_at(db_path, monkeypatch):
    cfg = alembic_config(str(db_path))

    command.upgrade(cfg, "0001")
    with sqlite3.connect(db_path) as conn:
        conn.execute(
            "INSERT INTO users (id, login, password_hash, created_at) VALUES (1, 'anna', 'x', '2026-01-01 10:00:00')"
        )
        conn.execute(
            "INSERT INTO plants (id, owner_id, name, watering_interval_days, created_at) "
            "VALUES (1, 1, 'Фикус', 7, '2026-01-02 09:30:00')"
        )
        conn.execute(
            "INSERT INTO waterings (id, plant_id, watered_at, created_at) "
            "VALUES (1, 1, '2026-01-03 09:30:00', '2026-01-03 09:30:00')"
        )
        conn.commit()

    command.upgrade(cfg, "head")

    with sqlite3.connect(db_path) as conn:
        row = conn.execute(
            "SELECT name, created_at, updated_at FROM plants WHERE id = 1"
        ).fetchone()
        columns = {info[1] for info in conn.execute("PRAGMA table_info(plants)")}
        waterings = conn.execute("SELECT COUNT(*) FROM waterings").fetchone()[0]

    assert row[0] == "Фикус"
    assert row[1] == "2026-01-02 09:30:00"
    assert row[2] == "2026-01-02 09:30:00", "старая строка получает updated_at = created_at"
    assert "updated_at" in columns
    assert waterings == 1, "связанные строки не потеряны"


def test_fresh_database_reaches_head(db_path):
    cfg = alembic_config(str(db_path))

    command.upgrade(cfg, "head")

    with sqlite3.connect(db_path) as conn:
        tables = {row[0] for row in conn.execute("SELECT name FROM sqlite_master WHERE type='table'")}
    assert {"users", "sessions", "plants", "waterings"} <= tables


def test_downgrade_removes_updated_at(db_path):
    cfg = alembic_config(str(db_path))

    command.upgrade(cfg, "head")
    command.downgrade(cfg, "0001")

    with sqlite3.connect(db_path) as conn:
        columns = {info[1] for info in conn.execute("PRAGMA table_info(plants)")}
    assert "updated_at" not in columns
