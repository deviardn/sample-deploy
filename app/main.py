"""sample-deploy: aplikasi CRUD kecil (catatan/to-do) di atas PostgreSQL, untuk melatih alur deploy
laptop -> BIDICS Devops -> AWS. Sengaja sederhana; yang diuji adalah alur deploy, bukan fiturnya."""
import os
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, HTTPException, Response
from fastapi.responses import FileResponse
from psycopg.rows import dict_row
from pydantic import BaseModel, Field

from . import db

APP_VERSION = os.environ.get("APP_VERSION", "dev")
APP_ENV = os.environ.get("APP_ENV", "local")
STATIC = Path(__file__).parent / "static"


class ItemIn(BaseModel):
    title: str = Field(min_length=1, max_length=200)
    note: str = Field(default="", max_length=5000)
    done: bool = False


class ItemPatch(BaseModel):
    title: str | None = Field(default=None, min_length=1, max_length=200)
    note: str | None = Field(default=None, max_length=5000)
    done: bool | None = None


@asynccontextmanager
async def lifespan(_: FastAPI):
    yield
    db.close()


app = FastAPI(title="sample-deploy", version=APP_VERSION, lifespan=lifespan)


@app.get("/health")
def health():
    """Liveness: proses hidup (tidak menyentuh database)."""
    return {"status": "ok"}


@app.get("/ready")
def ready(response: Response):
    """Readiness: database terjangkau."""
    try:
        with db.pool().connection() as c:
            c.execute("SELECT 1")
        return {"status": "ready"}
    except Exception:
        response.status_code = 503
        return {"status": "database tidak terjangkau"}


@app.get("/api/info")
def info():
    return {"app": "sample-deploy", "version": APP_VERSION, "environment": APP_ENV}


def _q(conn, sql, params=(), many=False):
    """Jalankan satu perintah dan ambil hasilnya selagi kursor masih terbuka."""
    with conn.cursor(row_factory=dict_row) as cur:
        cur.execute(sql, params)
        return cur.fetchall() if many else cur.fetchone()


@app.get("/api/items")
def list_items(limit: int = 100, offset: int = 0):
    limit = max(1, min(limit, 500))
    with db.pool().connection() as conn:
        return _q(conn, "SELECT * FROM items ORDER BY id DESC LIMIT %s OFFSET %s", (limit, max(0, offset)), many=True)


@app.post("/api/items", status_code=201)
def create_item(body: ItemIn):
    with db.pool().connection() as conn:
        return _q(conn, "INSERT INTO items (title, note, done) VALUES (%s,%s,%s) RETURNING *",
                  (body.title, body.note, body.done))


@app.get("/api/items/{item_id}")
def get_item(item_id: int):
    with db.pool().connection() as conn:
        row = _q(conn, "SELECT * FROM items WHERE id=%s", (item_id,))
    if not row:
        raise HTTPException(404, "item tidak ditemukan")
    return row


@app.patch("/api/items/{item_id}")
def update_item(item_id: int, body: ItemPatch):
    data = body.model_dump(exclude_unset=True)
    if not data:
        raise HTTPException(422, "tidak ada yang diubah")
    sets = ", ".join(f"{k}=%s" for k in data)  # kunci dari model (whitelist), bukan masukan pengguna
    with db.pool().connection() as conn:
        row = _q(conn, f"UPDATE items SET {sets}, updated_at=now() WHERE id=%s RETURNING *",
                 (*data.values(), item_id))
    if not row:
        raise HTTPException(404, "item tidak ditemukan")
    return row


@app.delete("/api/items/{item_id}", status_code=204)
def delete_item(item_id: int):
    with db.pool().connection() as conn:
        n = conn.execute("DELETE FROM items WHERE id=%s", (item_id,)).rowcount
    if not n:
        raise HTTPException(404, "item tidak ditemukan")
    return Response(status_code=204)


@app.get("/", include_in_schema=False)
def index():
    return FileResponse(STATIC / "index.html")
