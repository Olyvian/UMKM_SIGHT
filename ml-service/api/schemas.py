"""Skema request & response Pydantic untuk FastAPI ML Service UMKM Sight."""

from __future__ import annotations

from pydantic import BaseModel, Field


class HistoryPoint(BaseModel):
    date: str = Field(..., description="Tanggal transaksi (YYYY-MM-DD)")
    quantity: float = Field(..., description="Jumlah terjual pada tanggal tersebut")


class PredictRequest(BaseModel):
    product_id: str = Field(..., description="Kode SKU atau UUID produk")
    store_id: str | None = Field(default=None, description="ID toko (opsional)")
    horizon_days: int = Field(default=7, ge=1, le=30, description="Horizon prediksi (1-30 hari)")
    current_stock: float = Field(default=0.0, ge=0.0, description="Stok fisik saat ini")
    lead_time_days: int = Field(default=3, ge=1, le=60, description="Lama pengadaan barang (hari)")
    history: list[HistoryPoint] | None = Field(
        default=None,
        description="Riwayat penjualan harian opsional untuk inferensi/fit langsung",
    )
    use_sarima: bool = Field(
        default=True,
        description="Sertakan SARIMA/SARIMA-Trend saat melatih langsung dari history",
    )


class PredictionPoint(BaseModel):
    date: str
    predicted_qty: float
    lower_bound: float
    upper_bound: float


class StockoutResponse(BaseModel):
    status: str
    days_until_stockout: int | None
    estimated_date: str | None
    current_stock: float
    lead_time_days: int
    should_alert: bool
    message: str


class PredictResponse(BaseModel):
    product_id: str
    status: str  # "ok" | "insufficient_data"
    message: str
    model: str | None = None
    source: str  # "registry_cache" | "live_fit" | "none"
    horizon_days: int
    avg_daily_demand: float | None = None
    predictions: list[PredictionPoint] = Field(default_factory=list)
    stockout: StockoutResponse
    metrics: dict[str, float | None] = Field(default_factory=dict)
    trained_at: str | None = None
    data_last_date: str | None = None
    pipeline_version: str
    elapsed_ms: float


class HealthResponse(BaseModel):
    status: str
    pipeline_version: str
    available_models_count: int
    cached_models_count: int
    supabase_configured: bool


class ModelInfo(BaseModel):
    product_id: str
    model_name: str
    trained_at: str
    data_last_date: str | None = None
    pipeline_version: str
    metrics: dict[str, float | None] = Field(default_factory=dict)


class ModelsResponse(BaseModel):
    pipeline_version: str
    total: int
    models: list[ModelInfo] = Field(default_factory=list)


class SyncStoreRequest(BaseModel):
    horizon_days: int = Field(default=7, ge=7, le=30)
    lead_time_days: int = Field(default=3, ge=1, le=60)
    use_sarima: bool = True


class SyncStoreProductSummary(BaseModel):
    stock_code: str
    status: str
    model: str | None = None
    days_until_stockout: int | None = None
    message: str


class SyncStoreResponse(BaseModel):
    store_id: str
    synced_count: int
    skipped_count: int
    failed_count: int
    products: list[SyncStoreProductSummary]
    elapsed_ms: float


class TrainRequest(BaseModel):
    data_path: str | None = Field(
        default=None,
        description="Path CSV/XLSX opsional; kosongkan untuk memakai dataset default",
    )
    horizon_days: int = Field(default=7, ge=7, le=30)
    limit: int | None = Field(default=None, ge=1, description="Batasi jumlah produk yang dilatih")
    use_sarima: bool = True
    activate_threshold_mape: float = Field(
        default=20.0,
        description="Ambang batas MAPE (%) maksimum agar model otomatis diaktifkan",
    )
    force_activate: bool = False


class TrainResponse(BaseModel):
    status: str
    products_trained: int
    avg_mape_pct: float | None
    avg_mae: float | None
    avg_rmse: float | None
    activated_in_supabase: bool
    ml_model_id: str | None = None
    pipeline_version: str
    elapsed_ms: float
