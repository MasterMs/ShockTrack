from functools import lru_cache
from pathlib import Path
from typing import Literal

from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

BASE_DIR = Path(__file__).resolve().parent.parent


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=BASE_DIR / ".env",
        env_file_encoding="utf-8",
        case_sensitive=False,
        extra="ignore",
    )

    server_host: str = Field(default="127.0.0.1", min_length=1)
    server_port: int = Field(default=8765, ge=1, le=65535)
    log_level: Literal[
        "critical", "error", "warning", "info", "debug", "trace"
    ] = "info"
    reload: bool = False

    serial_port: str = Field(default="COM5", min_length=1)
    baud_rate: int = Field(default=115200, gt=0)
    retry_seconds: float = Field(default=2, gt=0)

    log_dir: Path = Path("logs")
    model_path: Path = Path("models/shocktrack_motion5.joblib")

    firebase_cred_path: Path
    firebase_bucket: str = Field(min_length=1)
    firebase_user: str = Field(default="test_user", min_length=1)
    signed_url_minutes: int = Field(default=15, ge=1, le=10080)

    chart_samples: int = Field(default=240, ge=2)
    telemetry_timeout_ms: int = Field(default=1500, gt=0)
    ws_retry_ms: int = Field(default=2000, gt=0)
    status_poll_ms: int = Field(default=5000, gt=0)
    refresh_interval_ms: int = Field(default=250, gt=0)

    @field_validator("log_dir", "model_path", "firebase_cred_path", mode="before")
    @classmethod
    def reject_empty_paths(cls, value):
        if isinstance(value, str) and not value.strip():
            raise ValueError("Path must not be empty")
        return value

    @field_validator("log_dir", "model_path", "firebase_cred_path")
    @classmethod
    def resolve_paths(cls, value: Path) -> Path:
        path = value.expanduser()
        return (BASE_DIR / path).resolve()

    def public_config(self) -> dict[str, int]:
        return {
            "chart_samples": self.chart_samples,
            "telemetry_timeout_ms": self.telemetry_timeout_ms,
            "ws_retry_ms": self.ws_retry_ms,
            "status_poll_ms": self.status_poll_ms,
            "refresh_interval_ms": self.refresh_interval_ms,
        }


@lru_cache
def get_settings() -> Settings:
    return Settings()