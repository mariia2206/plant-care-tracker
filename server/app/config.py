"""Настройки приложения. Значения читаются из переменных окружения."""
import os
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent

DATABASE_URL = os.getenv(
    "DATABASE_URL",
    f"sqlite:///{(BASE_DIR / 'data' / 'app.db').as_posix()}",
)

# Сколько живёт сессия (в часах). Токен хранится в базе в виде хеша.
SESSION_TTL_HOURS = int(os.getenv("SESSION_TTL_HOURS", "8"))

DEFAULT_PAGE_SIZE = 20
MAX_PAGE_SIZE = 50

# Разрешённые источники для CORS (через запятую). Для отладки можно "*".
CORS_ORIGINS = [origin.strip() for origin in os.getenv("CORS_ORIGINS", "*").split(",") if origin.strip()]
