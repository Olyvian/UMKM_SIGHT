"""Konfigurasi Appium dan kredensial uji dari file .env atau environment."""

from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
SCREENSHOT_DIR = BASE_DIR / "screenshots"


def load_dotenv(path: Path | None = None) -> None:
    """Muat pasangan KEY=VALUE dari .env ke os.environ bila belum diset."""
    env_file = path or (BASE_DIR / ".env")
    if not env_file.exists():
        return
    for raw_line in env_file.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, value = line.split("=", 1)
        key = key.strip()
        value = value.strip().strip('"').strip("'")
        if key and key not in os.environ:
            os.environ[key] = value


@dataclass(frozen=True)
class Settings:
    appium_url: str
    app_package: str
    app_activity: str
    udid: str
    app_path: str
    qa_email: str
    qa_password: str
    qa_user_name: str
    qa_store_name: str
    qa_8char_email: str
    qa_8char_password: str
    qa_new_email: str
    qa_update_email: str

    @classmethod
    def from_env(cls) -> "Settings":
        load_dotenv()
        return cls(
            appium_url=os.getenv("APPIUM_URL", "http://127.0.0.1:4723"),
            app_package=os.getenv(
                "APPIUM_APP_PACKAGE", "id.ac.polinema.umkm_sight_mobile"
            ),
            app_activity=os.getenv("APPIUM_APP_ACTIVITY", ".MainActivity"),
            udid=os.getenv("APPIUM_UDID", "").strip(),
            app_path=os.getenv("APPIUM_APP_PATH", "").strip(),
            qa_email=os.getenv("QA_EMAIL", "").strip(),
            qa_password=os.getenv("QA_PASSWORD", ""),
            qa_user_name=os.getenv("QA_USER_NAME", "").strip(),
            qa_store_name=os.getenv("QA_STORE_NAME", "").strip(),
            qa_8char_email=os.getenv("QA_8CHAR_EMAIL", "").strip(),
            qa_8char_password=os.getenv("QA_8CHAR_PASSWORD", ""),
            qa_new_email=os.getenv("QA_NEW_EMAIL", "").strip(),
            qa_update_email=os.getenv("QA_UPDATE_EMAIL", "").strip(),
        )
