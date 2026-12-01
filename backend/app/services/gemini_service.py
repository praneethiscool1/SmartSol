"""Safe, stateless Gemini explanation adapter for validated SmartSol summaries."""

from __future__ import annotations

import threading
import time
from collections import deque
from collections.abc import Callable
from typing import Any

import httpx
from google import genai

try:
    from google.genai._gaos.lib.compat_errors import APITimeoutError
except ImportError:
    APITimeoutError = ()  # type: ignore[assignment, misc]

from ..core.config import Settings, settings
from ..schemas.gemini import GeminiExplanationDraft, GeminiExplanationResponse, GeminiStatusResponse
from ..schemas.report import AnalysisResponse
from ..schemas.session import SessionAnalysisRequest


from .gemini_common import _clean_schema, _extract_json_text, build_prompt, safe_payload
from .gemini_errors import (
    GeminiProviderError as GeminiProviderError,
    GeminiRateLimitError as GeminiRateLimitError,
    GeminiTimeoutError as GeminiTimeoutError,
    GeminiUnavailableError as GeminiUnavailableError,
)


_TIMEOUT_TYPES = (
    TimeoutError,
    httpx.TimeoutException,
    *([APITimeoutError] if isinstance(APITimeoutError, type) else ()),
)


def _is_timeout(error: BaseException) -> bool:
    if isinstance(error, _TIMEOUT_TYPES):
        return True
    if error.__cause__ and _is_timeout(error.__cause__):
        return True
    name = type(error).__name__.lower()
    return "timeout" in name


class GeminiService:
    def __init__(
        self,
        configuration: Settings = settings,
        client_factory: Callable[..., Any] = genai.Client,
    ) -> None:
        self._settings = configuration
        self._client_factory = client_factory
        self._request_times: deque[float] = deque()
        self._rate_limit_lock = threading.Lock()

    def status(self) -> GeminiStatusResponse:
        configured = self._settings.gemini_api_key is not None
        return GeminiStatusResponse(
            configured=configured,
            model=self._settings.gemini_model,
            detail=(
                "Gemini is configured for simulated demonstration summaries only."
                if configured
                else "Gemini is not configured. SmartSol will continue using its local rule engine."
            ),
        )

    def explain(
        self, request: SessionAnalysisRequest, analysis: AnalysisResponse
    ) -> GeminiExplanationResponse:
        if request.data_source != "simulated":
            raise GeminiUnavailableError(
                "Cloud explanations are limited to simulated demonstration data in this phase."
            )
        if not self._settings.gemini_api_key:
            raise GeminiUnavailableError("Gemini is not configured on this backend.")
        self._check_rate_limit()
        payload = self._safe_payload(request, analysis)
        prompt = self._prompt(payload)
        try:
            client = self._client_factory(api_key=self._settings.gemini_api_key)
            schema = _clean_schema(GeminiExplanationDraft.model_json_schema())
            interaction = client.interactions.create(
                api_version="v1",
                automatic_continuation=False,
                model=self._settings.gemini_model,
                input=prompt,
                store=False,
                generation_config={
                    "max_output_tokens": self._settings.gemini_max_output_tokens,
                    "temperature": 0.2,
                    "thinking_level": self._settings.gemini_thinking_level,
                },
                response_format={
                    "type": "text",
                    "mime_type": "application/json",
                    "schema": schema,
                },
                timeout=self._settings.gemini_request_timeout_seconds,
            )
            output_text = getattr(interaction, "output_text", None)
            if not isinstance(output_text, str) or not output_text.strip():
                raise GeminiProviderError("Gemini returned no usable explanation.")
            json_text = _extract_json_text(output_text)
            draft = GeminiExplanationDraft.model_validate_json(json_text)
        except GeminiProviderError:
            raise
        except (
            TimeoutError,
            httpx.TimeoutException,
            *([APITimeoutError] if isinstance(APITimeoutError, type) else ()),
        ) as error:
            raise GeminiTimeoutError("Gemini request timed out.") from error
        except Exception as error:
            if _is_timeout(error):
                raise GeminiTimeoutError("Gemini request timed out.") from error
            code = getattr(error, "status_code", None) or getattr(error, "code", None)
            if code == 429:
                raise GeminiRateLimitError("Gemini quota or rate limit was reached.") from error
            raise GeminiProviderError("Gemini could not generate an explanation safely.") from error
        return GeminiExplanationResponse(
            **{**draft.model_dump(), "is_demo": request.data_source == "simulated"},
            model=self._settings.gemini_model,
            source_analysis=analysis,
        )

    def _check_rate_limit(self) -> None:
        with self._rate_limit_lock:
            now = time.monotonic()
            while self._request_times and self._request_times[0] <= now - 60:
                self._request_times.popleft()
            if len(self._request_times) >= self._settings.gemini_max_requests_per_minute:
                raise GeminiRateLimitError("SmartSol's Gemini request limit has been reached. Try again later.")
            self._request_times.append(now)

    _safe_payload = staticmethod(safe_payload)
    _prompt = staticmethod(build_prompt)
