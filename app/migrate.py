"""Migrasi skema (idempoten). Dijalankan sebagai Job/service `migrate` SEBELUM aplikasi: `python -m app.migrate`.
Mencoba ulang sampai database siap (Job k8s bisa mulai sebelum PostgreSQL ready)."""
import sys
import time

import psycopg

from .db import database_url

DDL = """
CREATE TABLE IF NOT EXISTS items (
    id         BIGSERIAL PRIMARY KEY,
    title      TEXT        NOT NULL CHECK (length(title) BETWEEN 1 AND 200),
    note       TEXT        NOT NULL DEFAULT '',
    done       BOOLEAN     NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
"""


def migrate(retries: int = 36, wait: float = 5.0) -> None:
    for _ in range(retries):
        try:
            with psycopg.connect(database_url(), connect_timeout=5) as conn:
                conn.execute(DDL)
            print("migrasi selesai", flush=True)
            return
        except psycopg.OperationalError as e:
            print("menunggu database:", type(e).__name__, flush=True)
            time.sleep(wait)
    sys.exit("database tidak tersedia")


if __name__ == "__main__":
    migrate()
