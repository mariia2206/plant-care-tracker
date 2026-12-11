"""Зависимости FastAPI: проверка сессии и владельца записи."""
from __future__ import annotations

from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.orm import Session as DbSession

from .db import get_db
from .models import Session, User, utcnow
from .security import token_hash

bearer_scheme = HTTPBearer(auto_error=False)


def unauthorized(message: str = "Требуется вход") -> HTTPException:
    return HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail=message,
        headers={"WWW-Authenticate": "Bearer"},
    )


def get_current_session(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    db: DbSession = Depends(get_db),
) -> Session:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise unauthorized()

    session = db.scalar(
        select(Session).where(
            Session.token_hash == token_hash(credentials.credentials),
            Session.revoked_at.is_(None),
            Session.expires_at > utcnow(),
        )
    )
    if session is None:
        raise unauthorized("Сессия недействительна или истекла")
    return session


def get_current_user(session: Session = Depends(get_current_session)) -> User:
    return session.user
