"""Предметное правило: полив не раньше интервала растения."""
from __future__ import annotations

from datetime import timedelta

from app.models import utcnow


def iso(moment) -> str:
    return moment.replace(microsecond=0).isoformat()


def test_first_watering_is_allowed(api):
    api.create_user("anna")
    headers = api.auth("anna")
    plant = api.create_plant(headers, watering_interval_days=3)

    response = api.client.post(f"/plants/{plant['id']}/waterings", json={}, headers=headers)

    assert response.status_code == 201
    assert response.json()["plant_id"] == plant["id"]


def test_second_watering_too_early_returns_409(api):
    api.create_user("anna")
    headers = api.auth("anna")
    plant = api.create_plant(headers, watering_interval_days=3)

    first = api.client.post(f"/plants/{plant['id']}/waterings", json={}, headers=headers)
    second = api.client.post(f"/plants/{plant['id']}/waterings", json={}, headers=headers)

    assert first.status_code == 201
    assert second.status_code == 409
    body = second.json()
    assert body["code"] == "WATERING_TOO_EARLY"
    assert body["days_left"] >= 1
    assert body["next_allowed_at"]
    assert "Слишком рано" in body["detail"]

    history = api.client.get(f"/plants/{plant['id']}/waterings", headers=headers)
    assert len(history.json()) == 1, "отказ не должен создавать запись"


def test_boundary_exactly_interval_is_allowed(api):
    api.create_user("anna")
    headers = api.auth("anna")
    plant = api.create_plant(headers, watering_interval_days=3)

    earlier = iso(utcnow() - timedelta(days=3))
    old = api.client.post(
        f"/plants/{plant['id']}/waterings", json={"watered_at": earlier}, headers=headers
    )
    now = api.client.post(f"/plants/{plant['id']}/waterings", json={}, headers=headers)

    assert old.status_code == 201
    assert now.status_code == 201, "ровно интервал — граница допустимого"


def test_rule_uses_plant_interval_after_patch(api):
    api.create_user("anna")
    headers = api.auth("anna")
    plant = api.create_plant(headers, watering_interval_days=1)
    api.client.post(f"/plants/{plant['id']}/waterings", json={}, headers=headers)

    api.client.patch(f"/plants/{plant['id']}", json={"watering_interval_days": 30}, headers=headers)
    blocked = api.client.post(f"/plants/{plant['id']}/waterings", json={}, headers=headers)

    assert blocked.status_code == 409


def test_watering_history_and_next_watering(api):
    api.create_user("anna")
    headers = api.auth("anna")
    plant = api.create_plant(headers, watering_interval_days=5)

    api.client.post(f"/plants/{plant['id']}/waterings", json={"note": "вечером"}, headers=headers)
    card = api.client.get(f"/plants/{plant['id']}", headers=headers).json()

    assert card["last_watered_at"]
    assert card["next_watering_at"]
    history = api.client.get(f"/plants/{plant['id']}/waterings", headers=headers).json()
    assert history[0]["note"] == "вечером"
