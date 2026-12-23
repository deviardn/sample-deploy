"""Uji CRUD terhadap PostgreSQL sungguhan (TEST_DATABASE_URL). Dilewati bila tidak diatur."""
import os

import pytest

URL = os.environ.get("TEST_DATABASE_URL")
pytestmark = pytest.mark.skipif(not URL, reason="TEST_DATABASE_URL belum diatur")


@pytest.fixture(scope="module")
def client():
    os.environ["DATABASE_URL"] = URL
    from fastapi.testclient import TestClient

    from app import db
    from app.main import app
    from app.migrate import migrate

    migrate(retries=3, wait=1)
    with TestClient(app) as c:
        yield c
    db.close()


def test_health_ready_info(client):
    assert client.get("/health").json() == {"status": "ok"}
    assert client.get("/ready").status_code == 200
    assert client.get("/api/info").json()["app"] == "sample-deploy"


def test_crud_cycle(client):
    r = client.post("/api/items", json={"title": "belajar deploy", "note": "laptop ke aws"})
    assert r.status_code == 201
    item = r.json()
    assert item["done"] is False
    iid = item["id"]
    assert client.get(f"/api/items/{iid}").json()["title"] == "belajar deploy"
    r = client.patch(f"/api/items/{iid}", json={"done": True})
    assert r.json()["done"] is True and r.json()["title"] == "belajar deploy"
    assert any(i["id"] == iid for i in client.get("/api/items").json())
    assert client.delete(f"/api/items/{iid}").status_code == 204
    assert client.get(f"/api/items/{iid}").status_code == 404
    assert client.delete(f"/api/items/{iid}").status_code == 404


def test_validasi(client):
    assert client.post("/api/items", json={"title": ""}).status_code == 422
    assert client.post("/api/items", json={"title": "x" * 201}).status_code == 422
    assert client.patch("/api/items/1", json={}).status_code == 422
