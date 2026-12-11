"""Вход, профиль и выход: токен живёт в базе и отзывается при выходе."""
from __future__ import annotations


def test_login_returns_token_and_user(api):
    api.create_user("anna", "secret123")

    body = api.login("anna", "secret123")

    assert body["token_type"] == "bearer"
    assert body["access_token"]
    assert body["user"]["login"] == "anna"
    assert body["expires_at"]


def test_login_rejects_wrong_password_and_unknown_login(api):
    api.create_user("anna", "secret123")

    wrong = api.client.post("/auth/login", json={"login": "anna", "password": "nope"})
    unknown = api.client.post("/auth/login", json={"login": "nobody", "password": "secret123"})

    assert wrong.status_code == 401
    assert unknown.status_code == 401
    # Ответ одинаковый: существование логина не раскрывается.
    assert wrong.json()["detail"] == unknown.json()["detail"]


def test_me_requires_valid_session(api):
    api.create_user("anna", "secret123")
    headers = api.auth("anna")

    ok = api.client.get("/auth/me", headers=headers)
    without = api.client.get("/auth/me")
    broken = api.client.get("/auth/me", headers={"Authorization": "Bearer nope"})

    assert ok.status_code == 200 and ok.json()["login"] == "anna"
    assert without.status_code == 401
    assert broken.status_code == 401


def test_logout_revokes_token(api):
    api.create_user("anna", "secret123")
    headers = api.auth("anna")

    logout = api.client.post("/auth/logout", headers=headers)
    after = api.client.get("/auth/me", headers=headers)

    assert logout.status_code == 204
    assert after.status_code == 401


def test_login_validation_returns_422(api):
    response = api.client.post("/auth/login", json={"login": "", "password": ""})
    assert response.status_code == 422
