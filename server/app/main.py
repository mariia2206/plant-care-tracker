"""Точка входа FastAPI-приложения."""
from __future__ import annotations

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from . import config
from .routers import auth, plants

app = FastAPI(
    title="Plant Care API",
    version="1.0.0",
    description=(
        "Сервер трекера ухода за растениями: вход по сессии, растения владельца "
        "и поливы с предметным правилом интервала."
    ),
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=config.CORS_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(plants.router)


@app.get("/health", tags=["service"])
def health() -> dict[str, str]:
    return {"status": "ok"}
