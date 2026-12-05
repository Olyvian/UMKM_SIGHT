"""Unit test untuk FastAPI ML Service (`api/main.py`) dan `registry.py`."""

from __future__ import annotations

from datetime import date, timedelta
from pathlib import Path

import pandas as pd
import pytest
from fastapi.testclient import TestClient

from api.main import app
from umkm_ml import config, registry
from umkm_ml.models import MovingAverageForecaster

client = TestClient(app)


def _make_history(days: int, base_qty: float = 10.0) -> list[dict]:
    start = date(2026, 1, 1)
    return [
        {
            "date": (start + timedelta(days=i)).isoformat(),
            "quantity": base_qty + (i % 4),
        }
        for i in range(days)
    ]


def test_health_endpoint_ok():
    resp = client.get("/health")
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "ok"
    assert body["pipeline_version"] == registry.PIPELINE_VERSION
    assert isinstance(body["available_models_count"], int)


def test_registry_save_and_load_cache(tmp_path: Path):
    registry.clear_cache()
    series = pd.Series(
        [10.0, 12.0, 11.0, 13.0, 12.0, 14.0, 11.0] * 5,
        index=pd.date_range("2026-01-01", periods=35, freq="D"),
    )
    model = MovingAverageForecaster().fit(series)
    meta = registry.ModelMetadata(
        product_id="TEST-SKU-01",
        model_name="moving_average",
        trained_at="2026-12-05T00:00:00+00:00",
        data_last_date="2026-02-04",
        metrics={"mae": 1.25, "rmse": 1.5, "mape": 0.11, "wape": 0.10},
    )
    saved_path = registry.save_model("TEST-SKU-01", model, meta, artifact_dir=tmp_path)
    assert saved_path.exists()
    assert registry.cached_count() == 1

    # Load dari cache
    loaded = registry.load_model("TEST-SKU-01", artifact_dir=tmp_path, use_cache=True)
    assert loaded is not None
    assert loaded.metadata.model_name == "moving_average"
    assert loaded.metadata.metrics["mae"] == pytest.approx(1.25)

    # Load ulang dari disk setelah cache dibersihkan
    registry.clear_cache()
    loaded_disk = registry.load_model("TEST-SKU-01", artifact_dir=tmp_path, use_cache=True)
    assert loaded_disk is not None
    assert loaded_disk.metadata.data_last_date == "2026-02-04"


def test_predict_live_history_cukup_dan_cepat(tmp_path: Path, monkeypatch):
    monkeypatch.setattr(config, "ARTIFACT_DIR", tmp_path)
    registry.clear_cache()

    resp = client.post(
        "/predict",
        json={
            "product_id": "KOP-01",
            "horizon_days": 7,
            "current_stock": 25,
            "lead_time_days": 3,
            "use_sarima": False,
            "history": _make_history(60, base_qty=10.0),
        },
    )
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "ok"
    assert body["source"] == "live_fit"
    assert len(body["predictions"]) == 7
    assert body["elapsed_ms"] < 5000.0
    assert body["stockout"]["status"] == "will_run_out"
    assert body["stockout"]["days_until_stockout"] is not None
    for p in body["predictions"]:
        assert p["lower_bound"] <= p["predicted_qty"] <= p["upper_bound"]

    # Panggilan kedua tanpa history harus langsung pakai cache registry (< 1 detik!)
    resp2 = client.post(
        "/predict",
        json={
            "product_id": "KOP-01",
            "horizon_days": 14,
            "current_stock": 0,
            "lead_time_days": 3,
        },
    )
    assert resp2.status_code == 200
    body2 = resp2.json()
    assert body2["status"] == "ok"
    assert body2["source"] == "registry_cache"
    assert len(body2["predictions"]) == 14
    assert body2["elapsed_ms"] < 1000.0
    assert body2["stockout"]["status"] == "out_of_stock"
    assert body2["stockout"]["should_alert"] is True
    assert body2["data_last_date"] is not None
    assert body2["pipeline_version"] == registry.PIPELINE_VERSION


def test_predict_history_kurang_dari_28_hari_mengembalikan_insufficient_data(
    tmp_path: Path, monkeypatch
):
    monkeypatch.setattr(config, "ARTIFACT_DIR", tmp_path)
    registry.clear_cache()

    resp = client.post(
        "/predict",
        json={
            "product_id": "BARU-01",
            "horizon_days": 7,
            "current_stock": 15,
            "use_sarima": False,
            "history": _make_history(10, base_qty=5.0),
        },
    )
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "insufficient_data"
    assert body["predictions"] == []


def test_models_endpoint_menampilkan_metadata_versi(tmp_path: Path, monkeypatch):
    monkeypatch.setattr(config, "ARTIFACT_DIR", tmp_path)
    registry.clear_cache()

    series = pd.Series(
        [10.0, 12.0, 11.0, 13.0, 12.0, 14.0, 11.0] * 5,
        index=pd.date_range("2026-01-01", periods=35, freq="D"),
    )
    model = MovingAverageForecaster().fit(series)
    meta = registry.ModelMetadata(
        product_id="META-01",
        model_name="moving_average",
        trained_at="2026-12-05T00:00:00+00:00",
        data_last_date="2026-02-04",
        metrics={"mae": 1.0, "rmse": 1.2, "mape": 0.1, "wape": 0.09},
    )
    registry.save_model("META-01", model, meta, artifact_dir=tmp_path)

    resp = client.get("/models")
    assert resp.status_code == 200
    body = resp.json()
    assert body["pipeline_version"] == registry.PIPELINE_VERSION
    assert body["total"] == 1
    entry = body["models"][0]
    assert entry["product_id"] == "META-01"
    assert entry["data_last_date"] == "2026-02-04"
    assert entry["pipeline_version"] == registry.PIPELINE_VERSION
    assert entry["metrics"]["mae"] == pytest.approx(1.0)


def test_admin_endpoints_dilindungi_api_secret(monkeypatch):
    monkeypatch.setenv("ML_API_SECRET", "rahasia-tim-umkm")

    resp_no_key = client.post("/train", json={"use_sarima": False, "limit": 1})
    assert resp_no_key.status_code == 401

    resp_wrong_key = client.post(
        "/sync-store/store-123",
        headers={"X-Admin-Api-Key": "salah"},
    )
    assert resp_wrong_key.status_code == 401
