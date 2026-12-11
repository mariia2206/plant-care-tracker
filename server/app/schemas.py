"""Схемы Pydantic: входные данные и ответы разделены."""
from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field


class LoginIn(BaseModel):
    login: str = Field(min_length=1, max_length=64)
    password: str = Field(min_length=1, max_length=128)


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    login: str


class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_at: datetime
    user: UserOut


class PlantIn(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    species: str | None = Field(default=None, max_length=120)
    location: str | None = Field(default=None, max_length=80)
    watering_interval_days: int = Field(default=7, ge=1, le=90)
    notes: str | None = Field(default=None, max_length=500)


class PlantPatch(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=120)
    species: str | None = Field(default=None, max_length=120)
    location: str | None = Field(default=None, max_length=80)
    watering_interval_days: int | None = Field(default=None, ge=1, le=90)
    notes: str | None = Field(default=None, max_length=500)


class PlantOut(BaseModel):
    id: int
    name: str
    species: str | None
    location: str | None
    watering_interval_days: int
    notes: str | None
    created_at: datetime
    updated_at: datetime
    last_watered_at: datetime | None = None
    next_watering_at: datetime | None = None


class PlantPage(BaseModel):
    items: list[PlantOut]
    next_cursor: str | None = None


class WateringIn(BaseModel):
    watered_at: datetime | None = None
    note: str | None = Field(default=None, max_length=300)


class WateringOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    plant_id: int
    watered_at: datetime
    note: str | None
    created_at: datetime


class RuleError(BaseModel):
    detail: str
    code: str
    days_left: int
    next_allowed_at: datetime
