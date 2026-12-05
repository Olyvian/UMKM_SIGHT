"""Model registry ringan untuk menyimpan, memuat, dan meng-cache model ML.

Menutup celah GAP-02:
  - Sebelumnya file ``.pkl`` hanya ditulis lewat ``pickle.dump`` tanpa pernah
    di-load ulang, sehingga setiap permintaan prediksi harus melatih ulang.
  - Modul ini menyediakan ``save_model()`` dan ``load_model()`` beserta
    cache di memori agar inferensi FastAPI berjalan dalam hitungan milidetik
    (jauh di bawah target PRD < 5 detik).
"""

from __future__ import annotations

import json
import logging
import pickle
from dataclasses import asdict, dataclass, field
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from . import config
from .models import BaseForecaster

logger = logging.getLogger(__name__)
PIPELINE_VERSION = "1.1.0"


def _safe_slug(value: object) -> str:
    text = str(value).strip().lower()
    allowed = []
    for char in text:
        if char.isalnum():
            allowed.append(char)
        elif char in {" ", "-", "_", "/", "."}:
            allowed.append("_")
    slug = "".join(allowed).strip("_")
    while "__" in slug:
        slug = slug.replace("__", "_")
    return slug or "produk"


@dataclass
class ModelMetadata:
    product_id: str
    model_name: str
    trained_at: str
    data_last_date: str | None = None
    pipeline_version: str = PIPELINE_VERSION
    metrics: dict[str, float | None] = field(default_factory=dict)

    def to_dict(self) -> dict[str, Any]:
        return asdict(self)

    @classmethod
    def from_dict(cls, data: dict[str, Any]) -> "ModelMetadata":
        return cls(
            product_id=str(data.get("product_id", "")),
            model_name=str(data.get("model_name", "unknown")),
            trained_at=str(
                data.get("trained_at", datetime.now(timezone.utc).isoformat())
            ),
            data_last_date=data.get("data_last_date"),
            pipeline_version=str(data.get("pipeline_version", PIPELINE_VERSION)),
            metrics=dict(data.get("metrics") or {}),
        )


@dataclass
class LoadedModel:
    model: BaseForecaster
    metadata: ModelMetadata


# Cache di memori: kunci = (str(artifact_dir.resolve()), slug)
_MODEL_CACHE: dict[tuple[str, str], LoadedModel] = {}


def clear_cache() -> None:
    """Bersihkan seluruh cache model di memori."""
    _MODEL_CACHE.clear()


def cached_count() -> int:
    """Jumlah model yang sedang aktif di cache memori."""
    return len(_MODEL_CACHE)


def available_model_files(artifact_dir: Path | None = None) -> list[Path]:
    """Daftar seluruh file ``product_*_model.pkl`` di folder artefak."""
    base = artifact_dir or config.ARTIFACT_DIR
    if not base.exists():
        return []
    return sorted(base.glob("product_*_model.pkl"))


def list_model_metadata(artifact_dir: Path | None = None) -> list[ModelMetadata]:
    """Daftar metadata semua model dari file ``*_meta.json`` tanpa memuat ``.pkl``.

    Dipakai endpoint ``/models`` agar klien (mis. web admin) bisa melihat versi
    model (``trained_at``, ``data_last_date``, ``pipeline_version``, metrik)
    tanpa membebani memori dengan memuat seluruh model ke cache.
    """
    base = artifact_dir or config.ARTIFACT_DIR
    if not base.exists():
        return []

    result: list[ModelMetadata] = []
    for meta_path in sorted(base.glob("product_*_meta.json")):
        try:
            data = json.loads(meta_path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            logger.warning("Metadata model rusak/terlewat: %s", meta_path.name)
            continue
        result.append(ModelMetadata.from_dict(data))
    return result


def _paths_for(product_id: str | int, artifact_dir: Path | None = None) -> tuple[Path, Path]:
    base = artifact_dir or config.ARTIFACT_DIR
    slug = _safe_slug(product_id)
    return base / f"product_{slug}_model.pkl", base / f"product_{slug}_meta.json"


def _load_fallback_metadata(
    product_id: str | int,
    model: BaseForecaster,
    artifact_dir: Path,
) -> ModelMetadata:
    """Bangun metadata dari file ``_metrics.json`` / ``_forecast.json`` lama
    bila ``_meta.json`` belum ada."""
    slug = _safe_slug(product_id)
    metrics_path = artifact_dir / f"product_{slug}_metrics.json"
    forecast_path = artifact_dir / f"product_{slug}_forecast.json"

    metrics: dict[str, float | None] = {}
    data_last_date: str | None = None
    trained_at = datetime.now(timezone.utc).isoformat()
    model_name = getattr(model, "name", "unknown")

    if forecast_path.exists():
        try:
            fc = json.loads(forecast_path.read_text(encoding="utf-8"))
            data_last_date = fc.get("history_last_date")
            trained_at = fc.get("generated_at", trained_at)
            model_name = fc.get("model", model_name)
        except Exception:
            pass

    if metrics_path.exists():
        try:
            m = json.loads(metrics_path.read_text(encoding="utf-8"))
            best = m.get("best_model", model_name)
            model_name = best
            for score in m.get("models", []):
                if (score.get("model") or score.get("name")) == best and score.get("available"):
                    metrics = {
                        "mae": score.get("mae"),
                        "rmse": score.get("rmse"),
                        "mape": score.get("mape"),
                        "wape": score.get("wape"),
                    }
                    break
        except Exception:
            pass

    return ModelMetadata(
        product_id=str(product_id),
        model_name=str(model_name),
        trained_at=str(trained_at),
        data_last_date=data_last_date,
        pipeline_version=PIPELINE_VERSION,
        metrics=metrics,
    )


def save_model(
    product_id: str | int,
    model: BaseForecaster,
    metadata: ModelMetadata,
    artifact_dir: Path | None = None,
) -> Path:
    """Simpan model terlatih + metadata ke disk dan perbarui cache memori."""
    base = artifact_dir or config.ARTIFACT_DIR
    base.mkdir(parents=True, exist_ok=True)
    model_path, meta_path = _paths_for(product_id, base)

    with model_path.open("wb") as handle:
        pickle.dump(model, handle, protocol=pickle.HIGHEST_PROTOCOL)

    meta_path.write_text(
        json.dumps(metadata.to_dict(), indent=2),
        encoding="utf-8",
    )

    cache_key = (str(base.resolve()), _safe_slug(product_id))
    _MODEL_CACHE[cache_key] = LoadedModel(model=model, metadata=metadata)
    return model_path


def load_model(
    product_id: str | int,
    artifact_dir: Path | None = None,
    use_cache: bool = True,
) -> LoadedModel | None:
    """Muat model terlatih dari cache memori atau disk.

    Mengembalikan ``None`` bila model untuk produk belum tersedia.
    """
    base = artifact_dir or config.ARTIFACT_DIR
    slug = _safe_slug(product_id)
    cache_key = (str(base.resolve()), slug)

    if use_cache and cache_key in _MODEL_CACHE:
        return _MODEL_CACHE[cache_key]

    model_path, meta_path = _paths_for(product_id, base)
    if not model_path.exists():
        return None

    try:
        with model_path.open("rb") as handle:
            model = pickle.load(handle)
    except (
        ModuleNotFoundError,
        ImportError,
        AttributeError,
        EOFError,
        pickle.UnpicklingError,
    ) as exc:
        logger.warning(
            "Model %s di %s tidak kompatibel dengan environment ini (%s); "
            "akan dilatih ulang bila data tersedia.",
            product_id,
            model_path.name,
            exc,
        )
        return None

    if meta_path.exists():
        meta_data = json.loads(meta_path.read_text(encoding="utf-8"))
        metadata = ModelMetadata.from_dict(meta_data)
    else:
        metadata = _load_fallback_metadata(product_id, model, base)

    loaded = LoadedModel(model=model, metadata=metadata)
    if use_cache:
        _MODEL_CACHE[cache_key] = loaded
    return loaded
