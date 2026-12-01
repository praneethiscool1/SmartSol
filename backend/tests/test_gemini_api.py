import asyncio
import json
from types import SimpleNamespace

import httpx
import pytest
from google import genai
from google.genai import types

from backend.app.api import routes
from backend.app.core.config import Settings
from backend.app.main import app
from backend.app.services.gemini_service import GeminiService
from backend.tests.test_api import _payload


def _request(method: str, path: str, **kwargs: object) -> httpx.Response:
    async def send() -> httpx.Response:
        transport = httpx.ASGITransport(app=app)
        async with httpx.AsyncClient(transport=transport, base_url="http://smartsol.test") as client:
            return await client.request(method, path, **kwargs)

    return asyncio.run(send())


def _draft() -> dict[str, object]:
    return {
        "report_title": "Simulated session explanation",
        "session_summary": "This is a simulated educational demonstration.",
        "key_observations": ["Eight normalized zones were supplied."],
        "baseline_explanation": "No personal baseline is available yet.",
        "metric_explanations": ["The values are normalized load indices."],
        "data_quality_explanation": "Simulated data are not physical measurements.",
        "safe_next_steps": ["Use repeated, consistent demonstrations."],
        "professional_assessment_guidance": "Discuss persistent symptoms with a qualified clinician.",
        "limitations": ["No trained ML model is used."],
        "is_demo": True,
    }


class _FakeInteractions:
    def __init__(self, output: str | Exception) -> None:
        self._output = output
        self.calls: list[dict[str, object]] = []

    def create(self, **kwargs: object) -> SimpleNamespace:
        self.calls.append(kwargs)
        if isinstance(self._output, Exception):
            raise self._output
        return SimpleNamespace(output_text=self._output)


class _FakeClient:
    def __init__(self, output: str | Exception) -> None:
        self.interactions = _FakeInteractions(output)


def _service(output: str | Exception, *, key: str | None = "test-key") -> GeminiService:
    config = Settings(
        gemini_api_key=key,
        gemini_model="gemini-3.6-flash",
        gemini_max_requests_per_minute=5,
    )
    return GeminiService(config, client_factory=lambda **_: _FakeClient(output))


def _body(*, consent: bool = True) -> dict[str, object]:
    return {"session_summary": _payload(), "consent_to_cloud_processing": consent}


def test_local_gemini_sends_one_stable_structured_request(monkeypatch: pytest.MonkeyPatch):
    calls = []
    def capture(request):
        calls.append(request.url.path)
        body = json.loads(request.content)
        assert body["store"] is False
        assert "response_mime_type" not in body
        assert body["response_format"]["mime_type"] == "application/json"
        return httpx.Response(200, json={
            "id": "v1_test",
            "object": "interaction",
            "status": "completed",
            "model": "gemini-3.6-flash",
            "steps": [{"type": "model_output", "content": [
                {"type": "text", "text": json.dumps(_draft())},
            ]}],
        })
    with httpx.Client(transport=httpx.MockTransport(capture)) as wire:
        sdk = genai.Client(api_key="synthetic-test-key", http_options=types.HttpOptions(httpx_client=wire))
        try:
            provider = GeminiService(Settings(gemini_api_key="synthetic-test-key"), client_factory=lambda **_: sdk)
            monkeypatch.setitem(app.dependency_overrides, routes.get_explanation_provider, lambda: provider)
            response = _request("POST", "/api/v1/ai/explain-session", json=_body())
            assert response.status_code == 200
            assert response.json()["generation_status"] == "generated"
            assert calls == ["/v1/interactions"]
        finally:
            sdk.close()


def test_gemini_status_without_key(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setitem(app.dependency_overrides, routes.get_explanation_provider, lambda: _service(json.dumps(_draft()), key=None))
    response = _request("GET", "/api/v1/ai/status")
    assert response.status_code == 200
    assert response.json()["configured"] is False


def test_gemini_explanation_uses_structured_mock_response(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setitem(app.dependency_overrides, routes.get_explanation_provider, lambda: _service(json.dumps(_draft())))
    response = _request("POST", "/api/v1/ai/explain-session", json=_body())
    assert response.status_code == 200
    body = response.json()
    assert body["provider"] == "google_gemini"
    assert body["model"] == "gemini-3.6-flash"
    assert body["generation_status"] == "generated"
    assert body["source_analysis"]["model_status"] == "no_trained_model"


def test_gemini_requires_separate_cloud_consent(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setitem(app.dependency_overrides, routes.get_explanation_provider, lambda: _service(json.dumps(_draft())))
    response = _request("POST", "/api/v1/ai/explain-session", json=_body(consent=False))
    assert response.status_code == 403


def test_gemini_rejects_physical_data_in_this_phase(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setitem(app.dependency_overrides, routes.get_explanation_provider, lambda: _service(json.dumps(_draft())))
    body = _body()
    body["session_summary"]["data_source"] = "physical_sensor"  # type: ignore[index]
    response = _request("POST", "/api/v1/ai/explain-session", json=body)
    assert response.status_code == 403


def test_gemini_malformed_response_is_not_forwarded(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setitem(app.dependency_overrides, routes.get_explanation_provider, lambda: _service("not JSON"))
    response = _request("POST", "/api/v1/ai/explain-session", json=_body())
    assert response.status_code == 502


def test_gemini_timeout_is_handled(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setitem(app.dependency_overrides, routes.get_explanation_provider, lambda: _service(TimeoutError()))
    response = _request("POST", "/api/v1/ai/explain-session", json=_body())
    assert response.status_code == 504


def test_gemini_quota_error_is_handled(monkeypatch: pytest.MonkeyPatch) -> None:
    error = RuntimeError("quota")
    error.status_code = 429  # type: ignore[attr-defined]
    monkeypatch.setitem(app.dependency_overrides, routes.get_explanation_provider, lambda: _service(error))
    response = _request("POST", "/api/v1/ai/explain-session", json=_body())
    assert response.status_code == 429


def test_gemini_safe_payload_excludes_raw_frames_and_identifiers() -> None:
    service = _service(json.dumps(_draft()))
    session = routes.SessionAnalysisRequest.model_validate(_payload())
    analysis = routes.analysis_service.analyze(session)
    payload = service._safe_payload(session, analysis)
    assert "zone_peak_load_indices" in payload
    assert payload["zone_peak_load_indices"]["heel_medial"] == 70
    assert "demo_pressure_scale" in payload
    assert "zone_peak_demo_kpa" in payload
    assert "zone_average_demo_kpa" in payload

    # Verify zone_peak_demo_kpa equals 4 * maximum_load_index
    for zone_summary in session.zone_summaries:
        z_name = zone_summary.zone
        expected_peak_kpa = round(zone_summary.maximum_load_index * 4.0, 1)
        expected_avg_kpa = round(zone_summary.average_load_index * 4.0, 1)
        assert payload["zone_peak_demo_kpa"][z_name] == expected_peak_kpa
        assert payload["zone_average_demo_kpa"][z_name] == expected_avg_kpa

    serialized = json.dumps(payload)
    assert "raw_frame" not in serialized
    assert "device_id" not in serialized
    assert "phone" not in serialized


def test_gemini_rate_limiting_concurrent_threads() -> None:
    from concurrent.futures import ThreadPoolExecutor
    from backend.app.services.gemini_service import GeminiRateLimitError

    service = _service(json.dumps(_draft()))
    # config has gemini_max_requests_per_minute = 5
    success_count = 0
    rate_limited_count = 0

    with ThreadPoolExecutor(max_workers=10) as executor:
        futures = [executor.submit(service._check_rate_limit) for _ in range(10)]
        for f in futures:
            try:
                f.result()
                success_count += 1
            except GeminiRateLimitError:
                rate_limited_count += 1

    assert success_count == 5
    assert rate_limited_count == 5



def test_provider_cannot_override_simulated_provenance(monkeypatch: pytest.MonkeyPatch) -> None:
    draft = _draft()
    draft["is_demo"] = False
    monkeypatch.setitem(app.dependency_overrides, routes.get_explanation_provider, lambda: _service(json.dumps(draft)))
    response = _request("POST", "/api/v1/ai/explain-session", json=_body())
    assert response.status_code == 200
    assert response.json()["is_demo"] is True


def test_prompt_gemini_kpa_contract() -> None:
    prompt = GeminiService._prompt({})
    assert "Never convert indices to kPa" not in prompt
    assert "zone_peak_demo_kpa" in prompt
    assert "zone_average_demo_kpa" in prompt
    assert "simulated demo kPa" in prompt
    assert "call any value high, low, safe or unsafe" in prompt
    assert "100-120 spm" not in prompt
    assert "Avoid comparisons with population ranges" in prompt
