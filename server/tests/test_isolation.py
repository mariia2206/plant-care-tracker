"""Изоляция аккаунтов: чужое растение не видно и не меняется."""
from __future__ import annotations


def test_other_account_gets_404(api):
    api.create_user("anna")
    api.create_user("boris")
    anna = api.auth("anna")
    boris = api.auth("boris")
    plant = api.create_plant(anna, name="Фикус")

    get = api.client.get(f"/plants/{plant['id']}", headers=boris)
    patch = api.client.patch(f"/plants/{plant['id']}", json={"name": "Чужое"}, headers=boris)
    delete = api.client.delete(f"/plants/{plant['id']}", headers=boris)
    water = api.client.post(f"/plants/{plant['id']}/waterings", json={}, headers=boris)
    history = api.client.get(f"/plants/{plant['id']}/waterings", headers=boris)

    assert [r.status_code for r in (get, patch, delete, water, history)] == [404, 404, 404, 404, 404]
    assert api.client.get(f"/plants/{plant['id']}", headers=anna).json()["name"] == "Фикус"


def test_lists_are_separated(api):
    api.create_user("anna")
    api.create_user("boris")
    anna = api.auth("anna")
    boris = api.auth("boris")
    api.create_plant(anna, name="Фикус")
    api.create_plant(boris, name="Орхидея")

    anna_items = api.client.get("/plants", headers=anna).json()["items"]
    boris_items = api.client.get("/plants", headers=boris).json()["items"]

    assert [item["name"] for item in anna_items] == ["Фикус"]
    assert [item["name"] for item in boris_items] == ["Орхидея"]


def test_new_session_sees_only_its_data(api):
    api.create_user("anna")
    api.create_user("boris")
    anna = api.auth("anna")
    api.create_plant(anna, name="Фикус")

    # Токен Анны отозван, вход под Борисом не даёт доступа к её записям.
    api.client.post("/auth/logout", headers=anna)
    boris = api.auth("boris")

    assert api.client.get("/plants", headers=anna).status_code == 401
    assert api.client.get("/plants", headers=boris).json()["items"] == []
