"""Маршруты входа, профиля и выхода."""
from __future__ import annotations

from datetime import timedelta

from fastapi import APIRouter, Depends, HTTPException, Response, status
from sqlalchemy import select
from sqlalchemy.orm import Session as DbSession

from .. import config
from ..deps import get_current_session, get_current_user
from ..db import get_db
from ..models import Session, User, utcnow
from ..schemas import LoginIn, TokenOut, UserOut
from ..security import new_token, token_hash, verify_password

router = APIRouter(prefix="/auth", tags=["auth"])


@router.post("/login", response_model=TokenOut)
def login(data: LoginIn, db: DbSession = Depends(get_db)) -> TokenOut:
    user = db.scalar(select(User).where(User.login == data.login))
    # Одинаковый ответ на неверный логин и пароль: не подсказываем, что существует.
    if user is None or not verify_password(data.password, user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Неверный логин или пароль",
            headers={"WWW-Authenticate": "Bearer"},
        )

    token = new_token()
    session = Session(
        user_id=user.id,
        token_hash=token_hash(token),
        expires_at=utcnow() + timedelta(hours=config.SESSION_TTL_HOURS),
    )
    db.add(session)
    db.commit()

    return TokenOut(access_token=token, expires_at=session.expires_at, user=UserOut.model_validate(user))


@router.get("/me", response_model=UserOut)
def me(user: User = Depends(get_current_user)) -> UserOut:
    return UserOut.model_validate(user)


@router.post("/logout", status_code=status.HTTP_204_NO_CONTENT)
def logout(
    response: Response,
    session: Session = Depends(get_current_session),
    db: DbSession = Depends(get_db),
) -> Response:
    session.revoked_at = utcnow()
    db.add(session)
    db.commit()
    response.status_code = status.HTTP_204_NO_CONTENT
    return response
