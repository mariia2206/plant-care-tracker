"""Маршруты растений и поливов. Здесь же живёт предметное правило полива."""
from __future__ import annotations

import base64
import binascii
import math
from datetime import datetime, timedelta

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import JSONResponse
from sqlalchemy import and_, func, or_, select, update
from sqlalchemy.orm import Session as DbSession

from .. import config
from ..db import get_db
from ..deps import get_current_user
from ..models import Plant, User, Watering, utcnow
from ..schemas import PlantIn, PlantOut, PlantPage, PlantPatch, RuleError, WateringIn, WateringOut

router = APIRouter(prefix="/plants", tags=["plants"])

RULE_CODE = "WATERING_TOO_EARLY"


# ---------------------------------------------------------------- пагинация
def encode_cursor(created_at: datetime, plant_id: int) -> str:
    raw = f"{created_at.isoformat()}|{plant_id}".encode("utf-8")
    return base64.urlsafe_b64encode(raw).decode("ascii")


def decode_cursor(cursor: str) -> tuple[datetime, int]:
    try:
        raw = base64.urlsafe_b64decode(cursor.encode("ascii")).decode("utf-8")
        created_at_raw, plant_id_raw = raw.rsplit("|", 1)
        return datetime.fromisoformat(created_at_raw), int(plant_id_raw)
    except (ValueError, binascii.Error, UnicodeDecodeError):
        raise HTTPException(status_code=422, detail="Некорректный курсор пагинации")


# ---------------------------------------------------------------- выборки
def get_owned_plant(db: DbSession, user: User, plant_id: int) -> Plant:
    plant = db.scalar(select(Plant).where(Plant.id == plant_id, Plant.owner_id == user.id))
    if plant is None:
        # 404 и для чужой, и для отсутствующей записи: не раскрываем чужие ID.
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Растение не найдено")
    return plant


def last_watered_at(db: DbSession, plant_id: int) -> datetime | None:
    return db.scalar(select(func.max(Watering.watered_at)).where(Watering.plant_id == plant_id))


def to_plant_out(plant: Plant, last: datetime | None) -> PlantOut:
    next_at = last + timedelta(days=plant.watering_interval_days) if last else None
    return PlantOut(
        id=plant.id,
        name=plant.name,
        species=plant.species,
        location=plant.location,
        watering_interval_days=plant.watering_interval_days,
        notes=plant.notes,
        created_at=plant.created_at,
        updated_at=plant.updated_at,
        last_watered_at=last,
        next_watering_at=next_at,
    )


# ---------------------------------------------------------------- растения
@router.get("", response_model=PlantPage)
def list_plants(
    q: str | None = Query(default=None, max_length=120),
    limit: int = Query(default=config.DEFAULT_PAGE_SIZE, ge=1, le=config.MAX_PAGE_SIZE),
    cursor: str | None = Query(default=None),
    db: DbSession = Depends(get_db),
    user: User = Depends(get_current_user),
) -> PlantPage:
    stmt = select(Plant).where(Plant.owner_id == user.id)

    if q:
        # SQLite не приводит регистр кириллицы в LIKE, поэтому сравниваем
        # заранее свёрнутые строки: fold() зарегистрирована в app.db.
        folded = func.fold if db.bind.dialect.name == "sqlite" else func.lower
        pattern = f"%{q.strip().casefold()}%"
        stmt = stmt.where(
            or_(folded(Plant.name).like(pattern), folded(Plant.species).like(pattern))
        )

    if cursor:
        created_at, plant_id = decode_cursor(cursor)
        stmt = stmt.where(
            or_(
                Plant.created_at < created_at,
                and_(Plant.created_at == created_at, Plant.id < plant_id),
            )
        )

    stmt = stmt.order_by(Plant.created_at.desc(), Plant.id.desc()).limit(limit + 1)
    rows = list(db.scalars(stmt))
    has_more = len(rows) > limit
    rows = rows[:limit]

    last_map: dict[int, datetime] = {}
    if rows:
        last_rows = db.execute(
            select(Watering.plant_id, func.max(Watering.watered_at))
            .where(Watering.plant_id.in_([p.id for p in rows]))
            .group_by(Watering.plant_id)
        ).all()
        last_map = {plant_id: last for plant_id, last in last_rows}

    next_cursor = encode_cursor(rows[-1].created_at, rows[-1].id) if has_more and rows else None
    return PlantPage(
        items=[to_plant_out(plant, last_map.get(plant.id)) for plant in rows],
        next_cursor=next_cursor,
    )


@router.post("", response_model=PlantOut, status_code=status.HTTP_201_CREATED)
def create_plant(
    data: PlantIn,
    db: DbSession = Depends(get_db),
    user: User = Depends(get_current_user),
) -> PlantOut:
    plant = Plant(owner_id=user.id, **data.model_dump())
    db.add(plant)
    db.commit()
    db.refresh(plant)
    return to_plant_out(plant, None)


@router.get("/{plant_id}", response_model=PlantOut)
def get_plant(
    plant_id: int,
    db: DbSession = Depends(get_db),
    user: User = Depends(get_current_user),
) -> PlantOut:
    plant = get_owned_plant(db, user, plant_id)
    return to_plant_out(plant, last_watered_at(db, plant.id))


@router.patch("/{plant_id}", response_model=PlantOut)
def update_plant(
    plant_id: int,
    data: PlantPatch,
    db: DbSession = Depends(get_db),
    user: User = Depends(get_current_user),
) -> PlantOut:
    plant = get_owned_plant(db, user, plant_id)
    for field, value in data.model_dump(exclude_unset=True).items():
        setattr(plant, field, value)
    plant.updated_at = utcnow()
    db.add(plant)
    db.commit()
    db.refresh(plant)
    return to_plant_out(plant, last_watered_at(db, plant.id))


@router.delete("/{plant_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_plant(
    plant_id: int,
    db: DbSession = Depends(get_db),
    user: User = Depends(get_current_user),
) -> None:
    plant = get_owned_plant(db, user, plant_id)
    db.delete(plant)  # поливы удаляются каскадом на уровне БД
    db.commit()


# ---------------------------------------------------------------- поливы
@router.get("/{plant_id}/waterings", response_model=list[WateringOut])
def list_waterings(
    plant_id: int,
    db: DbSession = Depends(get_db),
    user: User = Depends(get_current_user),
) -> list[WateringOut]:
    plant = get_owned_plant(db, user, plant_id)
    rows = db.scalars(
        select(Watering)
        .where(Watering.plant_id == plant.id)
        .order_by(Watering.watered_at.desc(), Watering.id.desc())
        .limit(50)
    )
    return [WateringOut.model_validate(row) for row in rows]


@router.post(
    "/{plant_id}/waterings",
    response_model=WateringOut,
    status_code=status.HTTP_201_CREATED,
    responses={409: {"model": RuleError, "description": "Полив слишком рано"}},
)
def add_watering(
    plant_id: int,
    data: WateringIn,
    db: DbSession = Depends(get_db),
    user: User = Depends(get_current_user),
):
    plant = get_owned_plant(db, user, plant_id)

    # Захватываем строку растения на запись: проверка правила и вставка
    # выполняются в одной транзакции, параллельный запрос ждёт и видит новый полив.
    db.execute(update(Plant).where(Plant.id == plant.id).values(updated_at=Plant.updated_at))

    effective = data.watered_at or utcnow()
    last = last_watered_at(db, plant.id)

    if last is not None:
        allowed_from = last + timedelta(days=plant.watering_interval_days)
        if effective < allowed_from:
            db.rollback()
            days_left = max(1, math.ceil((allowed_from - effective).total_seconds() / 86400))
            return JSONResponse(
                status_code=status.HTTP_409_CONFLICT,
                content={
                    "detail": (
                        f"Слишком рано: следующая поливка не раньше "
                        f"{allowed_from.strftime('%d.%m.%Y %H:%M')} (UTC)"
                    ),
                    "code": RULE_CODE,
                    "days_left": days_left,
                    "next_allowed_at": allowed_from.isoformat(),
                },
            )

    watering = Watering(plant_id=plant.id, watered_at=effective, note=data.note)
    db.add(watering)
    db.commit()
    db.refresh(watering)
    return WateringOut.model_validate(watering)

