"""Gemini Interactions provider for Cloudflare, using native async Fetch."""

import asyncio
import json
import math
from collections import deque
from functools import cache

from ..schemas.gemini import (
    GeminiExplanationDraft,
    GeminiExplanationResponse,
    GeminiStatusResponse,
)
from ..schemas.report import AnalysisResponse
from ..schemas.session import SessionAnalysisRequest
from .analysis_service import SessionAnalysisService
from .gemini_common import _clean_schema, _extract_json_text, build_prompt, safe_payload
from .gemini_errors import (
    GeminiProviderError,
    GeminiRateLimitError,
    GeminiTimeoutError,
    GeminiUnavailableError,
)

INTERACTIONS_URL = "https://generativelanguage.googleapis.com/v1beta/interactions"
MAX_REQUEST_BYTES = 16_384
MAX_RESPONSE_BYTES = 65_536
QUALITY_FLAGS = frozenset({
    "Gaps in the frame stream limit timing and baseline comparisons.",
    "Recovered interrupted recording; excluded from personal baselines.",
    "Too few sensor frames were recorded for a reliable pattern estimate.",
    "Frame timestamps are incomplete or out of order.",
    "One or more sensor readings were missing or invalid.",
    "One or more channels spent substantial time near the measurement limit.",
    "The recording did not contain enough changing load signal.",
    "The recording was too short for a useful walking-pattern estimate.",
    "Fewer than three repeatable loading cycles were detected.",
    "Values are normalized indices; calibrated pressure units are unavailable.",
    "This is simulated data and is only suitable for a demonstration.",
    "Short recording: trend estimates are limited.",
    "Record at least five seconds for a more useful demo summary.",
    "Simulated demo data in normalized load indices — not clinical pressure or diagnosis.",
})


@cache
def response_schema():
    return _clean_schema(GeminiExplanationDraft.model_json_schema())


async def fetch_interaction(url, headers, body, timeout):
    # Import the native bridge only when making an outbound request.
    from js import AbortController, Object, fetch
    from pyodide.ffi import JsException, to_js

    controller = AbortController.new()
    reader = None
    deadline = asyncio.timeout(timeout)
    options = to_js(
        {"method": "POST", "headers": headers, "body": body,
         "redirect": "manual", "signal": controller.signal},
        dict_converter=Object.fromEntries,
    )
    try:
        async with deadline:
            response = await fetch(url, options)
            status = int(response.status)
            if status != 200 or response.body is None:
                return status, b""
            reader = response.body.getReader()
            data = bytearray()
            while True:
                chunk = await reader.read()
                if chunk.done:
                    return status, bytes(data)
                if len(data) + chunk.value.byteLength > MAX_RESPONSE_BYTES:
                    raise GeminiProviderError("Gemini response exceeded the size limit.")
                data.extend(chunk.value.to_bytes())
    except Exception:
        if deadline.expired():
            raise TimeoutError("Gemini request timed out.") from None
        raise
    finally:
        # Abort pending native reads before releasing the lock. Cleanup must
        # not replace the timeout or the original upstream failure.
        controller.abort()
        if reader is not None:
            try:
                reader.releaseLock()
            except JsException:
                pass


class WorkerGeminiProvider:
    def __init__(self, env, reserve, fetch=fetch_interaction):
        self._env = env
        self._reserve = reserve
        self._fetch = fetch
        self._key = getattr(env, "GEMINI_API_KEY", None)
        self._model = getattr(env, "GEMINI_MODEL", None) or "gemini-3.6-flash"

    def status(self):
        configured = bool(self._key)
        return GeminiStatusResponse(
            configured=configured,
            model=self._model,
            detail=("Gemini is configured for simulated demonstration summaries only."
                    if configured else
                    "Gemini is not configured. SmartSol will continue using its local rule engine."),
        )

    async def explain_async(self, request: SessionAnalysisRequest, analysis: AnalysisResponse):
        if request.data_source != "simulated":
            raise GeminiUnavailableError("Cloud explanations are limited to simulated demonstration data in this phase.")
        if not self._key:
            raise GeminiUnavailableError("Gemini is not configured on this backend.")
        try:
            timeout = float(getattr(self._env, "GEMINI_REQUEST_TIMEOUT_SECONDS", "60"))
            tokens = int(getattr(self._env, "GEMINI_MAX_OUTPUT_TOKENS", "2048"))
            if not (math.isfinite(timeout) and 0 < timeout <= 60 and 0 < tokens <= 4096):
                raise ValueError
        except (TypeError, ValueError):
            raise GeminiUnavailableError("Gemini settings are invalid.") from None

        # Remove untrusted text from both the summary and the derived rule report.
        flags = list(dict.fromkeys(
            flag for flag in request.data_quality_flags
            if len(flag) <= 120 and flag in QUALITY_FLAGS
        ))
        summary = request
        sanitized_analysis = analysis
        if (flags != request.data_quality_flags or request.baseline_comparison is not None
                or request.pressure_unit_status != "normalized_load_index"):
            # The hosted provider receives only this demo session. Keep personal
            # reference aggregates in the deterministic report and local history.
            summary = request.model_copy(update={
                "data_quality_flags": flags,
                "baseline_comparison": None,
                "pressure_unit_status": "normalized_load_index",
            })
            sanitized_analysis = SessionAnalysisService().analyze(summary)
        body = json.dumps({
            "model": self._model,
            "input": build_prompt(safe_payload(summary, sanitized_analysis)),
            "store": False,
            "stream": False,
            "generation_config": {
                "max_output_tokens": tokens,
                "temperature": 0.2,
                "thinking_level": getattr(self._env, "GEMINI_THINKING_LEVEL", "low"),
            },
            "response_format": {
                "type": "text", "mime_type": "application/json", "schema": response_schema(),
            },
        }, separators=(",", ":"), allow_nan=False)
        if len(body.encode("utf-8")) > MAX_REQUEST_BYTES:
            raise GeminiProviderError("Gemini request exceeded the size limit.")

        await self._reserve()

        try:
            status, data = await self._fetch(INTERACTIONS_URL, {
                "x-goog-api-key": self._key,
                "content-type": "application/json",
                "accept": "application/json",
                "Api-Revision": "2026-05-20",
            }, body, timeout)
        except TimeoutError:
            raise GeminiTimeoutError("Gemini request timed out.") from None
        except Exception:
            raise GeminiProviderError("Gemini request failed.") from None

        if status == 429:
            raise GeminiRateLimitError("Gemini quota or rate limit was reached.")
        if status != 200:
            raise GeminiProviderError("Gemini request failed.")
        try:
            if len(data) > MAX_RESPONSE_BYTES:
                raise ValueError
            draft = GeminiExplanationDraft.model_validate_json(
                _extract_json_text(final_output_text(json.loads(data)))
            )
        except (ValueError, TypeError, KeyError, RecursionError):
            raise GeminiProviderError("Gemini returned an invalid explanation.") from None
        return GeminiExplanationResponse(
            **{**draft.model_dump(), "is_demo": True},
            model=self._model,
            source_analysis=sanitized_analysis,
        )


def final_output_text(interaction):
    if not isinstance(interaction, dict) or interaction.get("status") != "completed":
        raise ValueError
    steps = interaction["steps"]
    if not isinstance(steps, list):
        raise ValueError
    text = []
    for step in reversed(steps):
        if not isinstance(step, dict):
            raise ValueError
        kind = step.get("type")
        if kind == "thought":
            continue
        if kind == "user_input" or (text and kind != "model_output"):
            break
        if kind != "model_output":
            continue
        content = step["content"]
        if not isinstance(content, list):
            raise ValueError
        for part in reversed(content):
            if not isinstance(part, dict):
                raise ValueError
            if part.get("type") == "text":
                value = part["text"]
                if not isinstance(value, str):
                    raise ValueError
                text.append(value)
            elif text:
                return "".join(reversed(text))
    if not text:
        raise ValueError
    return "".join(reversed(text))
