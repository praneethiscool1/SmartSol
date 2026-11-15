from dataclasses import dataclass
import os

from dotenv import load_dotenv


load_dotenv(os.path.join(os.path.dirname(__file__), "..", "..", ".env"))


@dataclass(frozen=True)
class Settings:
    host: str = os.getenv("SMARTSOL_HOST", "127.0.0.1")
    port: int = int(os.getenv("SMARTSOL_PORT", "8000"))
    request_timeout_seconds: float = float(
        os.getenv("SMARTSOL_REQUEST_TIMEOUT_SECONDS", "10")
    )
    max_analyses_per_minute: int = int(
        os.getenv("SMARTSOL_MAX_ANALYSES_PER_MINUTE", "30")
    )
    gemini_api_key: str | None = os.getenv("GEMINI_API_KEY") or None
    gemini_model: str = os.getenv("GEMINI_MODEL", "gemini-3.6-flash")
    gemini_request_timeout_seconds: float = float(
        os.getenv("GEMINI_REQUEST_TIMEOUT_SECONDS", "60")
    )
    gemini_max_requests_per_minute: int = int(
        os.getenv("GEMINI_MAX_REQUESTS_PER_MINUTE", "5")
    )
    gemini_max_output_tokens: int = int(
        os.getenv("GEMINI_MAX_OUTPUT_TOKENS", "2048")
    )
    gemini_thinking_level: str = os.getenv("GEMINI_THINKING_LEVEL", "low")


settings = Settings()
