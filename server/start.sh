#!/usr/bin/env bash
# Стартовый скрипт для облачного хостинга (Render).
# Применяет миграции, загружает демо-данные и запускает API на выданном порту.
set -euo pipefail

cd "$(dirname "$0")"

alembic upgrade head
python seed.py

exec uvicorn app.main:app --host 0.0.0.0 --port "${PORT:-8000}"
