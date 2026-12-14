"""FastAPI Live ML Service untuk UMKM Sight (Tahap 2).

Endpoint utama:
  - GET  /health               : cek status layanan & jumlah model siap.
  - POST /predict              : prediksi real-time 1 produk (< 5 detik).
  - POST /sync-store/{store_id}: sinkronisasi prediksi seluruh produk toko ke Supabase.
  - POST /train                : latih ulang model & catat ke tabel ml_models.

Menjalankan di lokal:
    cd ml-service
    uvicorn api.main:app --reload --port 8000
"""

from __future__ import annotations

import logging
import os
import sys
import time
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from typing import Any

import pandas as pd
from dotenv import load_dotenv
from fastapi import Depends, FastAPI, Header, HTTPException, status
from fastapi.middleware.cors import CORSMiddleware

# Pastikan paket umkm_ml dapat diimpor saat dijalankan dari ml-service/ maupun root repo.
_API_DIR = Path(__file__).resolve().parent
_ML_ROOT = _API_DIR.parent
_SRC_DIR = _ML_ROOT / "src"
if str(_SRC_DIR) not in sys.path:
    sys.path.insert(0, str(_SRC_DIR))

load_dotenv(_ML_ROOT / ".env")

from umkm_ml import config, registry  # noqa: E402
from umkm_ml.evaluate import evaluate_models  # noqa: E402
from umkm_ml.models import create_model, default_models  # noqa: E402
from umkm_ml.pipeline import run as run_pipeline  # noqa: E402
from umkm_ml.preprocessing import InsufficientDataError, build_daily_series  # noqa: E402
from umkm_ml.stockout import estimate_stockout, no_forecast_estimate  # noqa: E402
from umkm_ml.supabase_sync import (  # noqa: E402
    _compute_bounds,
    _extract_best_metrics,
)

from .schemas import (  # noqa: E402
    HealthResponse,
    ModelInfo,
    ModelsResponse,
    PredictionPoint,
    PredictRequest,
    PredictResponse,
    StockoutResponse,
    SyncStoreProductSummary,
    SyncStoreRequest,
    SyncStoreResponse,
    TrainRequest,
    TrainResponse,
)

logger = logging.getLogger("umkm_ml.api")

app = FastAPI(
    title="UMKM Sight ML Service API",
    description=(
        "REST API Time Series Forecasting untuk peramalan permintaan harian "
        "dan estimasi waktu habis stok UMKM."
    ),
    version=registry.PIPELINE_VERSION,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# ---------------------------------------------------------------------------
# Helper autentikasi & koneksi Supabase
# ---------------------------------------------------------------------------


def _supabase_credentials() -> tuple[str, str]:
    url = os.environ.get("SUPABASE_URL", "").strip()
    key = (
        os.environ.get("SUPABASE_SERVICE_KEY", "").strip()
        or os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "").strip()
    )
    return url, key


def _get_supabase_client() -> Any:
    url, key = _supabase_credentials()
    if not url or not key:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=(
                "SUPABASE_URL dan SUPABASE_SERVICE_KEY belum dikonfigurasi "
                "di environment variable ml-service."
            ),
        )
    try:
        from supabase import create_client  # type: ignore[import]
    except ImportError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Package Python 'supabase' belum terpasang.",
        ) from exc
    return create_client(url, key)


def verify_admin_key(
    x_admin_api_key: str | None = Header(default=None, alias="X-Admin-Api-Key"),
) -> None:
    """Validasi header X-Admin-Api-Key bila ML_API_SECRET dikonfigurasi."""
    expected = os.environ.get("ML_API_SECRET", "").strip()
    if not expected:
        # Mode pengembangan lokal tanpa secret: izinkan namun catat log.
        return
    if not x_admin_api_key or x_admin_api_key.strip() != expected:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Header X-Admin-Api-Key tidak valid atau tidak disertakan.",
        )


def _select_models(use_sarima: bool) -> list:
    models = default_models()
    if use_sarima:
        return models
    return [m for m in models if not m.name.startswith("sarima")]


def _forecast_from_model(
    product_id: str,
    loaded: registry.LoadedModel,
    horizon_days: int,
    current_stock: float,
    lead_time_days: int,
    start_date: date,
) -> tuple[list[PredictionPoint], StockoutResponse, float]:
    fc = loaded.model.forecast_with_ci(horizon_days, alpha=0.05)
    mae = loaded.metadata.metrics.get("mae")

    points: list[PredictionPoint] = []
    mean_list: list[float] = []
    for idx in range(horizon_days):
        qty = max(0.0, float(fc.mean[idx]))
        lo, hi = _compute_bounds(
            qty, mae, float(fc.lower_bound[idx]), float(fc.upper_bound[idx])
        )
        fc_date = (start_date + timedelta(days=idx)).isoformat()
        points.append(
            PredictionPoint(
                date=fc_date,
                predicted_qty=round(qty, 2),
                lower_bound=lo,
                upper_bound=hi,
            )
        )
        mean_list.append(qty)

    est = estimate_stockout(
        daily_forecast=mean_list,
        current_stock=current_stock,
        start_date=start_date,
        lead_time_days=lead_time_days,
    )
    avg_daily = round(sum(mean_list) / len(mean_list), 2) if mean_list else 0.0
    stockout_resp = StockoutResponse(
        status=est.status,
        days_until_stockout=est.days_until_stockout,
        estimated_date=est.estimated_date,
        current_stock=est.current_stock,
        lead_time_days=est.lead_time_days,
        should_alert=est.should_alert,
        message=est.message,
    )
    return points, stockout_resp, avg_daily


def _fit_from_history(
    product_id: str,
    history_rows: list[dict[str, Any]],
    use_sarima: bool,
    artifact_dir: Path | None = None,
) -> registry.LoadedModel:
    df = pd.DataFrame(
        [
            {
                "product_id": product_id,
                "transaction_date": r["date"],
                "quantity": float(r["quantity"]),
            }
            for r in history_rows
        ]
    )
    series, _ = build_daily_series(df, product_id)
    evaluation = evaluate_models(series, models=_select_models(use_sarima))
    best_model = create_model(evaluation.best_name).fit(series)

    best_score = next(
        (s for s in evaluation.scores if s.name == evaluation.best_name), None
    )
    metrics: dict[str, float | None] = {}
    if best_score is not None:
        metrics = {
            "mae": best_score.mae,
            "rmse": best_score.rmse,
            "mape": best_score.mape,
            "wape": best_score.wape,
        }

    metadata = registry.ModelMetadata(
        product_id=str(product_id),
        model_name=evaluation.best_name,
        trained_at=datetime.now(timezone.utc).isoformat(),
        data_last_date=series.index.max().date().isoformat(),
        pipeline_version=registry.PIPELINE_VERSION,
        metrics=metrics,
    )
    registry.save_model(product_id, best_model, metadata, artifact_dir=artifact_dir)
    return registry.LoadedModel(model=best_model, metadata=metadata)


def _fit_from_default_dataset(
    product_id: str,
    use_sarima: bool,
) -> registry.LoadedModel | None:
    """Fallback: latih ulang 1 produk dari dataset default bila .pkl belum ada
    atau tidak kompatibel antar versi Python/pandas."""
    csv_path = config.DEFAULT_SALES_CSV
    if not csv_path.exists():
        return None

    from umkm_ml.importer import load_user_data

    raw = load_user_data(csv_path)
    prod_df = raw[raw["product_id"].astype(str) == str(product_id)]
    if prod_df.empty:
        return None

    series, _ = build_daily_series(prod_df, product_id)
    evaluation = evaluate_models(series, models=_select_models(use_sarima))
    best_model = create_model(evaluation.best_name).fit(series)

    best_score = next(
        (s for s in evaluation.scores if s.name == evaluation.best_name), None
    )
    metrics: dict[str, float | None] = {}
    if best_score is not None:
        metrics = {
            "mae": best_score.mae,
            "rmse": best_score.rmse,
            "mape": best_score.mape,
            "wape": best_score.wape,
        }

    metadata = registry.ModelMetadata(
        product_id=str(product_id),
        model_name=evaluation.best_name,
        trained_at=datetime.now(timezone.utc).isoformat(),
        data_last_date=series.index.max().date().isoformat(),
        pipeline_version=registry.PIPELINE_VERSION,
        metrics=metrics,
    )
    registry.save_model(product_id, best_model, metadata)
    return registry.LoadedModel(model=best_model, metadata=metadata)


# ---------------------------------------------------------------------------
# Endpoints
# ---------------------------------------------------------------------------


@app.get("/health", response_model=HealthResponse, tags=["System"])
def health() -> HealthResponse:
    url, key = _supabase_credentials()
    return HealthResponse(
        status="ok",
        pipeline_version=registry.PIPELINE_VERSION,
        available_models_count=len(registry.available_model_files()),
        cached_models_count=registry.cached_count(),
        supabase_configured=bool(url and key),
    )


@app.get("/models", response_model=ModelsResponse, tags=["System"])
def list_models() -> ModelsResponse:
    """Daftar metadata versi model yang tersedia (tanpa memuat file .pkl)."""
    metas = registry.list_model_metadata()
    return ModelsResponse(
        pipeline_version=registry.PIPELINE_VERSION,
        total=len(metas),
        models=[
            ModelInfo(
                product_id=meta.product_id,
                model_name=meta.model_name,
                trained_at=meta.trained_at,
                data_last_date=meta.data_last_date,
                pipeline_version=meta.pipeline_version,
                metrics=meta.metrics,
            )
            for meta in metas
        ],
    )


@app.post("/predict", response_model=PredictResponse, tags=["Forecasting"])
def predict(req: PredictRequest) -> PredictResponse:
    t0 = time.perf_counter()

    loaded: registry.LoadedModel | None = None
    source = "none"

    # 1. Bila history diberikan secara eksplisit, latih langsung (validasi >= 28 hari).
    if req.history is not None:
        try:
            loaded = _fit_from_history(
                req.product_id,
                [p.model_dump() for p in req.history],
                use_sarima=req.use_sarima,
            )
            source = "live_fit"
        except InsufficientDataError as exc:
            est = no_forecast_estimate(str(exc))
            return PredictResponse(
                product_id=req.product_id,
                status="insufficient_data",
                message=str(exc),
                model=None,
                source="none",
                horizon_days=req.horizon_days,
                avg_daily_demand=None,
                predictions=[],
                stockout=StockoutResponse(
                    status=est.status,
                    days_until_stockout=est.days_until_stockout,
                    estimated_date=est.estimated_date,
                    current_stock=req.current_stock,
                    lead_time_days=req.lead_time_days,
                    should_alert=est.should_alert,
                    message=est.message,
                ),
                metrics={},
                trained_at=None,
                pipeline_version=registry.PIPELINE_VERSION,
                elapsed_ms=round((time.perf_counter() - t0) * 1000, 2),
            )
    else:
        # 2. Gunakan model dari registry/cache (inferensi instan).
        loaded = registry.load_model(req.product_id)
        if loaded is not None:
            source = "registry_cache"
        else:
            # 3. Fallback bila .pkl lama tidak kompatibel / belum ada, coba latih
            #    ulang 1 produk dari dataset default bila SKU tersedia di sana.
            try:
                loaded = _fit_from_default_dataset(
                    req.product_id, use_sarima=req.use_sarima
                )
                if loaded is not None:
                    source = "dataset_refit"
            except InsufficientDataError:
                loaded = None

    if loaded is None:
        reason = (
            f"Model untuk produk '{req.product_id}' belum tersedia di registry "
            "dan riwayat penjualan tidak disertakan."
        )
        est = no_forecast_estimate(reason)
        return PredictResponse(
            product_id=req.product_id,
            status="insufficient_data",
            message=reason,
            model=None,
            source="none",
            horizon_days=req.horizon_days,
            avg_daily_demand=None,
            predictions=[],
            stockout=StockoutResponse(
                status=est.status,
                days_until_stockout=est.days_until_stockout,
                estimated_date=est.estimated_date,
                current_stock=req.current_stock,
                lead_time_days=req.lead_time_days,
                should_alert=est.should_alert,
                message=est.message,
            ),
            metrics={},
            trained_at=None,
            pipeline_version=registry.PIPELINE_VERSION,
            elapsed_ms=round((time.perf_counter() - t0) * 1000, 2),
        )

    start_date = datetime.now(timezone.utc).date() + timedelta(days=1)
    points, stockout_resp, avg_daily = _forecast_from_model(
        product_id=req.product_id,
        loaded=loaded,
        horizon_days=req.horizon_days,
        current_stock=req.current_stock,
        lead_time_days=req.lead_time_days,
        start_date=start_date,
    )

    return PredictResponse(
        product_id=req.product_id,
        status="ok",
        message=f"Prediksi {req.horizon_days} hari dibuat dengan model {loaded.metadata.model_name}.",
        model=loaded.metadata.model_name,
        source=source,
        horizon_days=req.horizon_days,
        avg_daily_demand=avg_daily,
        predictions=points,
        stockout=stockout_resp,
        metrics=loaded.metadata.metrics,
        trained_at=loaded.metadata.trained_at,
        data_last_date=loaded.metadata.data_last_date,
        pipeline_version=loaded.metadata.pipeline_version,
        elapsed_ms=round((time.perf_counter() - t0) * 1000, 2),
    )


@app.post(
    "/sync-store/{store_id}",
    response_model=SyncStoreResponse,
    tags=["Supabase Sync"],
    dependencies=[Depends(verify_admin_key)],
)
def sync_store(store_id: str, req: SyncStoreRequest | None = None) -> SyncStoreResponse:
    t0 = time.perf_counter()
    body = req or SyncStoreRequest()
    sb = _get_supabase_client()

    # 1. Ambil model aktif di ml_models (atau buat default bila belum ada).
    model_rows = (
        sb.table("ml_models")
        .select("id")
        .eq("is_active", True)
        .limit(1)
        .execute()
        .data
    )
    if model_rows:
        ml_model_id = model_rows[0]["id"]
    else:
        inserted = (
            sb.table("ml_models")
            .upsert(
                {
                    "name": "UMKM Sight Demand Forecast",
                    "version": registry.PIPELINE_VERSION,
                    "algorithm": "SARIMA",
                    "is_active": True,
                    "trained_at": datetime.now(timezone.utc).isoformat(),
                },
                on_conflict="name,version",
            )
            .execute()
            .data
        )
        ml_model_id = inserted[0]["id"]

    # 2. Ambil semua produk aktif milik store_id.
    products = (
        sb.table("products")
        .select("id, stock_code, current_stock")
        .eq("store_id", store_id)
        .eq("is_active", True)
        .execute()
        .data
    )

    synced = 0
    skipped = 0
    failed = 0
    summaries: list[SyncStoreProductSummary] = []
    start_date = datetime.now(timezone.utc).date() + timedelta(days=1)

    for prod in products:
        prod_uuid = prod["id"]
        sku = str(prod["stock_code"])
        current_stock = float(prod.get("current_stock") or 0.0)

        try:
            # Ambil mutasi penjualan (OUT) produk ini dari Supabase.
            moves = (
                sb.table("stock_movements")
                .select("quantity, created_at")
                .eq("product_id", prod_uuid)
                .eq("movement_type", "OUT")
                .order("created_at", desc=False)
                .execute()
                .data
            )

            loaded: registry.LoadedModel | None = None
            if moves:
                history_rows = [
                    {
                        "date": str(m["created_at"])[:10],
                        "quantity": float(m["quantity"]),
                    }
                    for m in moves
                ]
                try:
                    loaded = _fit_from_history(
                        sku, history_rows, use_sarima=body.use_sarima
                    )
                except InsufficientDataError:
                    loaded = registry.load_model(sku)
            else:
                loaded = registry.load_model(sku)

            if loaded is None:
                skipped += 1
                summaries.append(
                    SyncStoreProductSummary(
                        stock_code=sku,
                        status="insufficient_data",
                        message="Riwayat penjualan < 28 hari dan model belum ada di registry.",
                    )
                )
                continue

            points, stockout_resp, avg_daily = _forecast_from_model(
                product_id=sku,
                loaded=loaded,
                horizon_days=body.horizon_days,
                current_stock=current_stock,
                lead_time_days=body.lead_time_days,
                start_date=start_date,
            )

            fc_resp = (
                sb.table("forecasts")
                .insert(
                    {
                        "store_id": store_id,
                        "product_id": prod_uuid,
                        "ml_model_id": ml_model_id,
                        "horizon_days": body.horizon_days,
                        "days_until_stockout": stockout_resp.days_until_stockout,
                        "avg_daily_demand": avg_daily,
                        "generated_at": datetime.now(timezone.utc).isoformat(),
                    }
                )
                .execute()
                .data
            )
            fc_id = fc_resp[0]["id"]

            detail_rows = [
                {
                    "forecast_id": fc_id,
                    "store_id": store_id,
                    "forecast_date": p.date,
                    "predicted_qty": p.predicted_qty,
                    "lower_bound": p.lower_bound,
                    "upper_bound": p.upper_bound,
                }
                for p in points
            ]
            sb.table("forecast_details").insert(detail_rows).execute()
            sb.rpc("refresh_forecast_stockout", {"p_forecast_id": fc_id}).execute()

            synced += 1
            summaries.append(
                SyncStoreProductSummary(
                    stock_code=sku,
                    status="ok",
                    model=loaded.metadata.model_name,
                    days_until_stockout=stockout_resp.days_until_stockout,
                    message=stockout_resp.message,
                )
            )
        except Exception as exc:  # noqa: BLE001
            failed += 1
            logger.exception("Gagal sinkronisasi produk %s", sku)
            summaries.append(
                SyncStoreProductSummary(
                    stock_code=sku,
                    status="error",
                    message=str(exc),
                )
            )

    return SyncStoreResponse(
        store_id=store_id,
        synced_count=synced,
        skipped_count=skipped,
        failed_count=failed,
        products=summaries,
        elapsed_ms=round((time.perf_counter() - t0) * 1000, 2),
    )


@app.post(
    "/train",
    response_model=TrainResponse,
    tags=["Admin Training"],
    dependencies=[Depends(verify_admin_key)],
)
def train(req: TrainRequest | None = None) -> TrainResponse:
    t0 = time.perf_counter()
    body = req or TrainRequest()

    use_synthetic = body.data_path is None and not config.DEFAULT_SALES_CSV.exists()
    summary = run_pipeline(
        horizon=body.horizon_days,
        data_path=body.data_path,
        regenerate=use_synthetic,
        skip_sarima=not body.use_sarima,
        limit=body.limit,
    )
    registry.clear_cache()

    mape_vals: list[float] = []
    mae_vals: list[float] = []
    rmse_vals: list[float] = []
    trained_count = 0

    for prod in summary.get("products", []):
        if prod.get("status") != "ok":
            continue
        trained_count += 1
        m = _extract_best_metrics(prod)
        if m["mape"] is not None:
            mape_vals.append(float(m["mape"]) * 100.0)
        if m["mae"] is not None:
            mae_vals.append(float(m["mae"]))
        if m["rmse"] is not None:
            rmse_vals.append(float(m["rmse"]))

    avg_mape = round(sum(mape_vals) / len(mape_vals), 2) if mape_vals else None
    avg_mae = round(sum(mae_vals) / len(mae_vals), 4) if mae_vals else None
    avg_rmse = round(sum(rmse_vals) / len(rmse_vals), 4) if rmse_vals else None

    should_activate = body.force_activate or (
        avg_mape is not None and avg_mape <= body.activate_threshold_mape
    )

    activated = False
    ml_model_id: str | None = None
    url, key = _supabase_credentials()
    if url and key and trained_count > 0:
        sb = _get_supabase_client()
        version_tag = datetime.now(timezone.utc).strftime("%Y.%m.%d-%H%M")
        if should_activate:
            sb.table("ml_models").update({"is_active": False}).eq("is_active", True).execute()
        resp = (
            sb.table("ml_models")
            .insert(
                {
                    "name": "UMKM Sight Demand Forecast",
                    "version": version_tag,
                    "algorithm": "SARIMA" if body.use_sarima else "MOVING_AVERAGE",
                    "mape": avg_mape,
                    "mae": avg_mae,
                    "rmse": avg_rmse,
                    "is_active": should_activate,
                    "trained_at": datetime.now(timezone.utc).isoformat(),
                }
            )
            .execute()
        )
        if resp.data:
            ml_model_id = resp.data[0]["id"]
            activated = should_activate

    return TrainResponse(
        status="ok",
        products_trained=trained_count,
        avg_mape_pct=avg_mape,
        avg_mae=avg_mae,
        avg_rmse=avg_rmse,
        activated_in_supabase=activated,
        ml_model_id=ml_model_id,
        pipeline_version=registry.PIPELINE_VERSION,
        elapsed_ms=round((time.perf_counter() - t0) * 1000, 2),
    )
