"""Пагинация каталога: курсор, размер страницы, отсутствие дублей."""
from __future__ import annotations


def test_pages_follow_cursor_without_duplicates(api):
    api.create_user("anna")
    headers = api.auth("anna")
    created = [api.create_plant(headers, name=f"Растение {i:02d}")["id"] for i in range(25)]

    first = api.client.get("/plants", params={"limit": 10}, headers=headers).json()
    second = api.client.get(
        "/plants", params={"limit": 10, "cursor": first["next_cursor"]}, headers=headers
    ).json()
    third = api.client.get(
        "/plants", params={"limit": 10, "cursor": second["next_cursor"]}, headers=headers
    ).json()

    ids = [item["id"] for page in (first, second, third) for item in page["items"]]
    assert len(ids) == 25
    assert len(set(ids)) == 25, "страницы не дублируют записи"
    assert third["next_cursor"] is None
    assert sorted(ids) == sorted(created)


def test_limit_is_bounded(api):
    api.create_user("anna")
    headers = api.auth("anna")
    api.create_plant(headers)

    too_big = api.client.get("/plants", params={"limit": 100}, headers=headers)
    zero = api.client.get("/plants", params={"limit": 0}, headers=headers)

    assert too_big.status_code == 422
    assert zero.status_code == 422


def test_broken_cursor_returns_422(api):
    api.create_user("anna")
    headers = api.auth("anna")

    response = api.client.get("/plants", params={"cursor": "not-a-cursor"}, headers=headers)

    assert response.status_code == 422
