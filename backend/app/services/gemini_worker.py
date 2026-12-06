"""Gemini Interactions provider for Cloudflare, using native async Fetch."""

import asyncio
import json
import logging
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

from .gemini_stream import (
    MAX_STREAM_BYTES,
    GeminiReportStream,
    GeminiStreamProviderError,
    InvalidGeminiStream,
)

INTERACTIONS_URL = "https://generativelanguage.googleapis.com/v1/interactions"
MAX_REQUEST_BYTES = 16_384
MAX_RESPONSE_BYTES = 65_536
MAX_ERROR_BYTES = 4096
LOGGER = logging.getLogger(__name__)
PROVIDER_ERROR_CODES = frozenset({
    "INVALID_ARGUMENT", "UNAUTHENTICATED", "PERMISSION_DENIED", "NOT_FOUND",
    "RESOURCE_EXHAUSTED", "FAILED_PRECONDITION", "INTERNAL", "UNAVAILABLE",
    "DEADLINE_EXCEEDED", "invalid_request", "authentication_error",
    "permission_denied", "not_found", "rate_limit_error", "internal_error",
    "server_error", "overloaded_error",
})
PROVIDER_ERROR_REASONS = frozenset({
    "API_KEY_INVALID", "API_KEY_SERVICE_BLOCKED", "API_KEY_HTTP_REFERRER_BLOCKED",
    "API_KEY_IP_ADDRESS_BLOCKED", "CONSUMER_INVALID", "SERVICE_DISABLED",
    "BILLING_DISABLED", "RATE_LIMIT_EXCEEDED",
})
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


class GeminiFetchTimeout(TimeoutError):
    def __init__(self, status, *, output=None, output_state="none"):
        self.status = status
        self.output = output
        self.output_state = output_state


def classify_upstream_error(data):
    if not data or len(data) > MAX_ERROR_BYTES:
        return "unknown", "unknown"
    try:
        error = json.loads(data)["error"]
        code = next(
            (value for value in (error.get("status"), error.get("code"))
             if isinstance(value, str) and value in PROVIDER_ERROR_CODES),
            "unknown",
        )
        reason = next(
            (value for detail in error.get("details", []) if isinstance(detail, dict)
             for value in (detail.get("reason"),)
             if isinstance(value, str) and value in PROVIDER_ERROR_REASONS),
            "unknown",
        )
        return code, reason
    except (ValueError, TypeError, KeyError, AttributeError, RecursionError):
        return "unknown", "unknown"


@cache
def response_schema():
    return _clean_schema(GeminiExplanationDraft.model_json_schema())


async def fetch_interaction(url, headers, body, timeout):
    # Import the native bridge only when making an outbound request.
    from js import AbortController, Object, fetch
    from pyodide.ffi import JsException, to_js

    controller = AbortController.new()
    reader = None
    status = None
    stream = None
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
            if response.body is None:
                return status, b""
            reader = response.body.getReader()
            data = bytearray()
            mime_type = (response.headers.get("content-type") or "").split(";", 1)[0].strip()
            stream = GeminiReportStream() if status == 200 and mime_type == "text/event-stream" else None
            limit = MAX_RESPONSE_BYTES if status == 200 else MAX_ERROR_BYTES
            while True:
                chunk = await reader.read()
                if chunk.done:
                    if stream is not None:
                        raise InvalidGeminiStream
                    return status, bytes(data)
                if stream is not None:
                    if chunk.value.byteLength > MAX_STREAM_BYTES:
                        raise InvalidGeminiStream
                    output = stream.feed(chunk.value.to_bytes())
                    if output is not None:
                        return status, output
                    continue
                if len(data) + chunk.value.byteLength > limit:
                    if status != 200:
                        return status, b""
                    raise GeminiProviderError("Gemini response exceeded the size limit.")
                data.extend(chunk.value.to_bytes())
    except Exception:
        if deadline.expired():
            if status is not None and status != 200:
                return status, b""
            raise GeminiFetchTimeout(
                status,
                output=stream.finished_output() if stream is not None else None,
                output_state=stream.output_state if stream is not None else "none",
            ) from None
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
        # Optional server-side model used only after an upstream 503. It is never
        # chosen by the client and is ignored when equal to the primary model.
        fallback = getattr(env, "GEMINI_FALLBACK_MODEL", None) or None
        self._fallback_model = fallback if fallback and fallback != self._model else None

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
            if not (math.isfinite(timeout) and 0 < timeout <= 120 and 0 < tokens <= 4096):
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
        stream_response = getattr(self._env, "GEMINI_STREAM_RESPONSE", "false") == "true"
        prompt_input = (
            "Write a concise report. Use one short sentence per explanation "
            "and at most two items in each list. Keep every required JSON field.\n"
            + build_prompt(safe_payload(summary, sanitized_analysis))
        )

        def build_body(model):
            return json.dumps({
                "model": model,
                "input": prompt_input,
                "store": False,
                "stream": stream_response,
                "generation_config": {
                    "max_output_tokens": tokens,
                    "temperature": 0.2,
                    "thinking_level": getattr(self._env, "GEMINI_THINKING_LEVEL", "low"),
                },
                "response_format": {
                    "type": "text", "mime_type": "application/json", "schema": response_schema(),
                },
            }, separators=(",", ":"), allow_nan=False)

        body = build_body(self._model)
        if len(body.encode("utf-8")) > MAX_REQUEST_BYTES:
            raise GeminiProviderError("Gemini request exceeded the size limit.")
        used_model = self._model

        try:
            await self._reserve()
        except GeminiRateLimitError:
            LOGGER.warning("SmartSol Gemini quota=denied")
            raise

        recovered_draft = None
        try:
            headers = {
                "x-goog-api-key": self._key,
                "content-type": "application/json",
                "accept": "text/event-stream" if stream_response else "application/json",
            }
            loop = asyncio.get_running_loop()
            deadline = loop.time() + timeout
            status, data = await self._fetch(INTERACTIONS_URL, headers, body, timeout)
            if status == 503 and deadline - loop.time() > 5:
                LOGGER.warning(
                    "SmartSol Gemini quota=reserved upstream_http=503 outcome=retry fallback_model=%s",
                    "yes" if self._fallback_model else "no",
                )
                await asyncio.sleep(1)
                await self._reserve()
                remaining = deadline - loop.time()
                if remaining <= 0:
                    raise TimeoutError
                if self._fallback_model:
                    # The primary model is overloaded; retry on the configured
                    # server-side fallback instead of the same busy model.
                    used_model = self._fallback_model
                    body = build_body(used_model)
                status, data = await self._fetch(INTERACTIONS_URL, headers, body, remaining)
        except GeminiRateLimitError:
            raise
        except TimeoutError as error:
            fetch_timeout = error if isinstance(error, GeminiFetchTimeout) else None
            received_status = fetch_timeout.status if fetch_timeout is not None else None
            if received_status == 200 and fetch_timeout.output is not None:
                try:
                    # Recover only an exact, schema-valid JSON document from a
                    # closed output step. Partial or wrapped output stays a 504.
                    recovered_draft = GeminiExplanationDraft.model_validate_json(fetch_timeout.output)
                except (ValueError, TypeError, RecursionError):
                    pass
            if recovered_draft is None:
                LOGGER.warning(
                    "SmartSol Gemini quota=reserved outcome=timeout stage=%s upstream_http=%s output_state=%s",
                    "response_body" if received_status is not None else "response_headers",
                    received_status if received_status is not None else "unknown",
                    fetch_timeout.output_state if fetch_timeout is not None else "none",
                )
                raise GeminiTimeoutError("Gemini request timed out.") from None
            LOGGER.info("SmartSol Gemini quota=reserved upstream_http=200 outcome=recovered_closed_step")
            status, data = 200, ''
        except GeminiStreamProviderError as error:
            code, reason = classify_upstream_error(error.payload)
            LOGGER.warning(
                "SmartSol Gemini quota=reserved upstream_http=200 code=%s reason=%s",
                code, reason,
            )
            if code in {"RESOURCE_EXHAUSTED", "rate_limit_error"}:
                raise GeminiRateLimitError("Gemini quota or rate limit was reached.") from None
            raise GeminiProviderError("Gemini request failed.") from None
        except InvalidGeminiStream:
            LOGGER.warning("SmartSol Gemini quota=reserved upstream_http=200 invalid=event_stream")
            raise GeminiProviderError("Gemini returned an invalid explanation.") from None
        except Exception:
            LOGGER.warning("SmartSol Gemini quota=reserved outcome=fetch_failure")
            raise GeminiProviderError("Gemini request failed.") from None

        if status != 200:
            code, reason = classify_upstream_error(data)
            LOGGER.warning(
                "SmartSol Gemini quota=reserved upstream_http=%d code=%s reason=%s",
                status, code, reason,
            )
            if status == 504 or code == "DEADLINE_EXCEEDED":
                raise GeminiTimeoutError("Gemini exceeded its upstream deadline.") from None
            if status == 429:
                raise GeminiRateLimitError("Gemini quota or rate limit was reached.")
            raise GeminiProviderError("Gemini request failed.")
        stage = "interaction_json"
        try:
            if isinstance(data, str):
                output = data
            else:
                if len(data) > MAX_RESPONSE_BYTES:
                    raise ValueError
                interaction = json.loads(data)
                stage = "output_envelope"
                output = final_output_text(interaction)
            stage = "draft_validation"
            draft = recovered_draft or GeminiExplanationDraft.model_validate_json(_extract_json_text(output))
        except (ValueError, TypeError, KeyError, RecursionError):
            LOGGER.warning("SmartSol Gemini quota=reserved upstream_http=200 invalid=%s", stage)
            raise GeminiProviderError("Gemini returned an invalid explanation.") from None
        LOGGER.info("SmartSol Gemini quota=reserved upstream_http=200 outcome=validated")
        return GeminiExplanationResponse(
            **{**draft.model_dump(), "is_demo": True},
            model=used_model,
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
