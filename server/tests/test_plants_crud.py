"""CRUD растений и валидация полей."""
from __future__ import annotations


def test_create_and_read_plant(api):
    api.create_user("anna")
    headers = api.auth("anna")

    created = api.client.post(
        "/plants",
        json={
            "name": "Фикус",
            "species": "Ficus elastica",
            "location": "Гостиная",
            "watering_interval_days": 7,
            "notes": "Отстоянная вода",
        },
        headers=headers,
    )

    assert created.status_code == 201
    body = created.json()
    assert body["name"] == "Фикус"
    assert body["created_at"] and body["updated_at"]
    assert body["last_watered_at"] is None

    read = api.client.get(f"/plants/{body['id']}", headers=headers)
    assert read.status_code == 200 and read.json()["id"] == body["id"]


def test_patch_changes_only_given_fields(api):
    api.create_user("anna")
    headers = api.auth("anna")
    plant = api.create_plant(headers, name="Базилик", species="Ocimum basilicum", watering_interval_days=2)

    patched = api.client.patch(
        f"/plants/{plant['id']}", json={"watering_interval_days": 3}, headers=headers
    )

    assert patched.status_code == 200
    body = patched.json()
    assert body["watering_interval_days"] == 3
    assert body["name"] == "Базилик"
    assert body["species"] == "Ocimum basilicum"


def test_delete_plant_and_waterings(api):
    api.create_user("anna")
    headers = api.auth("anna")
    plant = api.create_plant(headers)
    api.client.post(f"/plants/{plant['id']}/waterings", json={}, headers=headers)

    deleted = api.client.delete(f"/plants/{plant['id']}", headers=headers)
    after = api.client.get(f"/plants/{plant['id']}", headers=headers)

    assert deleted.status_code == 204
    assert after.status_code == 404


def test_validation_errors(api):
    api.create_user("anna")
    headers = api.auth("anna")

    empty_name = api.client.post("/plants", json={"name": "", "watering_interval_days": 3}, headers=headers)
    bad_interval = api.client.post(
        "/plants", json={"name": "Кактус", "watering_interval_days": 0}, headers=headers
    )

    assert empty_name.status_code == 422
    assert bad_interval.status_code == 422


def test_list_search_and_filter(api):
    api.create_user("anna")
    headers = api.auth("anna")
    api.create_plant(headers, name="Фикус", species="Ficus elastica")
    api.create_plant(headers, name="Базилик", species="Ocimum basilicum")

    found = api.client.get("/plants", params={"q": "фикус"}, headers=headers)
    empty = api.client.get("/plants", params={"q": "орхидея"}, headers=headers)

    assert [item["name"] for item in found.json()["items"]] == ["Фикус"]
    assert empty.json()["items"] == []
