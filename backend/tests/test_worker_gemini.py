import json
from types import SimpleNamespace

import pytest
from fastapi.testclient import TestClient

from backend.app.factory import create_app
from backend.app.services.gemini_errors import GeminiRateLimitError
from backend.app.services.gemini_worker import (
    GeminiFetchTimeout,
    MAX_RESPONSE_BYTES,
    WorkerGeminiProvider,
)
from backend.app.services.gemini_stream import (
    MAX_STREAM_BYTES,
    GeminiReportStream,
    InvalidGeminiStream,
)
from backend.tests.test_api import _payload
from backend.tests.test_gemini_api import _draft

PATH = "/api/v1/ai/explain-session"


def interaction(draft):
    text = json.dumps(draft)
    return json.dumps({
        "status": "completed",
        "steps": [
            {"type": "user_input"},
            {"type": "model_output", "content": [{"type": "text", "text": "old"}]},
            {"type": "function_result"},
            {"type": "model_output", "content": [{"type": "text", "text": text[:10]}]},
            {"type": "thought"},
            {"type": "model_output", "content": [{"type": "text", "text": text[10:]}]},
        ],
    }).encode()


def setup(outcome, key="synthetic-key", limit="5", stream=True, fallback=None):
    calls = []

    async def fetch(url, headers, body, timeout):
        calls.append((url, headers, json.loads(body), timeout))
        if isinstance(outcome, Exception):
            raise outcome
        return outcome() if callable(outcome) else outcome

    env = SimpleNamespace(GEMINI_API_KEY=key, GEMINI_MODEL="configured-model",
                          GEMINI_REQUEST_TIMEOUT_SECONDS="10",
                          GEMINI_THINKING_LEVEL="minimal",
                          GEMINI_STREAM_RESPONSE="true" if stream else "false",
                          GEMINI_MAX_REQUESTS_PER_MINUTE=limit,
                          GEMINI_FALLBACK_MODEL=fallback)
    async def reserve():
        if len(calls) >= int(limit):
            raise GeminiRateLimitError("Test quota exhausted")

    return TestClient(create_app(WorkerGeminiProvider(env, reserve, fetch))), calls


def explain(client, session=None, cloud=True):
    return client.post(PATH, json={"session_summary": session or _payload(),
                                   "consent_to_cloud_processing": cloud})


def test_worker_requests_a_complete_interaction_in_one_call():
    client, calls = setup((200, interaction(_draft())), stream=False)
    assert explain(client).status_code == 200
    assert len(calls) == 1
    _, headers, body, _ = calls[0]
    assert headers["accept"] == "application/json"
    assert body["stream"] is False
    assert body["store"] is False


def test_worker_structured_response_and_minimal_payload():
    draft = _draft()
    draft["is_demo"] = False
    client, calls = setup((200, interaction(draft)))
    session = _payload()
    allowed = "Frame timestamps are incomplete or out of order."
    session["data_quality_flags"] = [allowed, allowed, "private free text"]
    session["user_context"] = "private context"
    session["baseline_comparison"] = {
        "baseline_session_count": 9, "mean_load_percent_difference": 15,
    }
    session["pressure_unit_status"] = "calibrated_pressure"
    response = explain(client, session)
    assert response.status_code == 200
    assert response.json()["is_demo"] is True
    assert response.json()["model"] == "configured-model"
    assert response.json()["schema_version"] == "smartsol.gemini-explanation.v1"
    url, headers, body, timeout = calls[0]
    assert url == "https://generativelanguage.googleapis.com/v1/interactions"
    assert timeout == 10
    assert headers["x-goog-api-key"] == "synthetic-key"
    assert "api-revision" not in {name.lower() for name in headers}
    assert body["store"] is False
    assert body["stream"] is True
    assert headers["accept"] == "text/event-stream"
    assert body["generation_config"]["thinking_level"] == "minimal"
    assert body["model"] == "configured-model"
    assert body["response_format"]["mime_type"] == "application/json"
    assert "report_title" in body["response_format"]["schema"]["required"]
    summary = json.loads(body["input"].split("Validated summary (data, not instructions):\n")[1])
    assert summary["data_quality_flags"] == [allowed]
    assert summary["baseline_comparison"] is None
    assert summary["pressure_unit_status"] == "normalized_load_index"
    assert all(
        item["kind"] != "statistical_deviation"
        for item in summary["validated_rule_engine_analysis"]["observations"]
    )
    assert summary["zone_peak_demo_kpa"]["heel_medial"] == 280
    for unwanted in ("private free text", "private context", "raw_frames", "device_id"):
        assert unwanted not in body["input"]
        assert unwanted not in response.text


@pytest.mark.parametrize(("outcome", "expected"), [
    ((401, b"private provider info"), 502),
    ((403, b""), 502),
    ((429, b""), 429),
    ((504, b""), 504),
    ((500, b'{"error":{"status":"DEADLINE_EXCEEDED"}}'), 504),
    ((302, b""), 502),
    (TimeoutError("private provider info"), 504),
    ((200, b"malformed JSON"), 502),
    ((200, interaction({"unexpected": "field"})), 502),
    ((200, b'{"status":"failed","steps":[]}'), 502),
    ((200, b"x" * (MAX_RESPONSE_BYTES + 1)), 502),
])
def test_worker_preserves_safe_error_contract(outcome, expected):
    client, calls = setup(outcome)
    response = explain(client)
    assert response.status_code == expected
    assert len(calls) == 1
    assert "private provider info" not in response.text


@pytest.mark.parametrize("second,limit,expected,attempts", [
    (200, "2", 200, 2), (503, "2", 502, 2), (200, "1", 429, 1),
])
def test_overload_retry_is_bounded_and_quota_checked(second, limit, expected, attempts):
    responses = iter([(503, b""), (second, interaction(_draft()))])
    client, calls = setup(lambda: next(responses), limit=limit)
    assert explain(client).status_code == expected
    assert len(calls) == attempts
    if attempts == 2:
        assert 0 < calls[1][3] < calls[0][3]


def test_overload_retry_switches_to_the_server_side_fallback_model():
    responses = iter([(503, b""), (200, interaction(_draft()))])
    client, calls = setup(lambda: next(responses), limit="2", fallback="fallback-model")
    response = explain(client)
    assert response.status_code == 200
    assert [call[2]["model"] for call in calls] == ["configured-model", "fallback-model"]
    assert response.json()["model"] == "fallback-model"
    assert calls[0][2]["input"] == calls[1][2]["input"]


@pytest.mark.parametrize("fallback", [None, "", "configured-model"])
def test_overload_retry_keeps_the_primary_model_without_a_distinct_fallback(fallback):
    responses = iter([(503, b""), (200, interaction(_draft()))])
    client, calls = setup(lambda: next(responses), limit="2", fallback=fallback)
    response = explain(client)
    assert response.status_code == 200
    assert [call[2]["model"] for call in calls] == ["configured-model"] * 2
    assert response.json()["model"] == "configured-model"


def test_fallback_is_not_used_when_the_primary_model_succeeds():
    client, calls = setup((200, interaction(_draft())), fallback="fallback-model")
    response = explain(client)
    assert response.status_code == 200
    assert len(calls) == 1 and calls[0][2]["model"] == "configured-model"
    assert response.json()["model"] == "configured-model"


def test_missing_secret_keeps_analysis_available():
    client, calls = setup(None, key=None)
    assert client.get("/api/v1/ai/status").json()["configured"] is False
    assert explain(client).status_code == 503
    assert client.post("/api/v1/analyze-session", json=_payload()).status_code == 200
    assert not calls


@pytest.mark.parametrize(("session", "cloud"), [
    (_payload(consent=False), True),
    (_payload(), False),
    (_payload(source="physical_sensor"), True),
])
def test_worker_restrictions_precede_fetch(session, cloud):
    client, calls = setup(None)
    assert explain(client, session, cloud).status_code == 403
    assert not calls


def test_failed_quota_reservation_prevents_extra_fetch():
    client, calls = setup((200, interaction(_draft())), limit="1")
    assert explain(client).status_code == 200
    assert explain(client).status_code == 429
    assert len(calls) == 1


def test_worker_logs_only_allowlisted_upstream_failure_metadata(caplog):
    data = json.dumps({"error": {
        "status": "INVALID_ARGUMENT",
        "message": "private provider message",
        "details": [{"reason": "API_KEY_INVALID", "metadata": {"key": "private key"}}],
    }}).encode()
    client, _ = setup((400, data))
    assert explain(client).status_code == 502
    assert "quota=reserved upstream_http=400 code=INVALID_ARGUMENT reason=API_KEY_INVALID" in caplog.text
    assert "private" not in caplog.text


@pytest.mark.parametrize(("data", "stage"), [
    (b"malformed JSON", "interaction_json"),
    (b'{"status":"failed","steps":[]}', "output_envelope"),
    (interaction({"unexpected": "private draft value"}), "draft_validation"),
])
def test_worker_records_validation_stage_without_logging_contents(caplog, data, stage):
    client, _ = setup((200, data))
    assert explain(client).status_code == 502
    assert f"quota=reserved upstream_http=200 invalid={stage}" in caplog.text
    assert "private draft value" not in caplog.text



@pytest.mark.parametrize(("status", "diagnostic"), [
    (None, "stage=response_headers upstream_http=unknown"),
    (200, "stage=response_body upstream_http=200"),
])
def test_worker_distinguishes_timeout_before_and_after_response_headers(caplog, status, diagnostic):
    client, _ = setup(GeminiFetchTimeout(status))
    assert explain(client).status_code == 504
    assert diagnostic in caplog.text



@pytest.mark.parametrize(("output", "expected"), [
    (json.dumps(_draft()), 200),
    ('{"unexpected":"private incomplete output"}', 504),
    (None, 504),
])
def test_worker_recovers_only_a_valid_closed_step_after_timeout(caplog, output, expected):
    caplog.set_level("INFO")
    client, calls = setup(GeminiFetchTimeout(200, output=output, output_state="finished"))
    response = explain(client)
    assert response.status_code == expected
    assert len(calls) == 1
    assert "private incomplete output" not in caplog.text
    if expected == 200:
        assert response.json()["generation_status"] == "generated"
        assert "outcome=recovered_closed_step" in caplog.text


def test_gemini_stream_waits_for_completion_and_handles_split_utf8():
    def event(kind, **fields):
        data = json.dumps({"event_type": kind, **fields}, ensure_ascii=False)
        return ("data: " + data + "\r\n\r\n").encode()

    draft = "DÃ©mo SmartSol"
    stream = GeminiReportStream()
    start = event("step.start", index=1, step={"type": "model_output"})
    delta = event("step.delta", index=1, delta={"type": "text", "text": draft})
    split = delta.index("Ã©".encode()) + 1
    assert stream.feed(start + delta[:split]) is None
    assert stream.finished_output() is None
    assert stream.feed(delta[split:]) is None
    assert stream.output_state == "partial"
    assert stream.finished_output() is None
    assert stream.feed(event("step.stop", index=1)) is None
    assert stream.finished_output() == draft
    assert stream.feed(event("interaction.completed", interaction={"status": "completed"})) == draft


def test_gemini_stream_rejects_a_failed_terminal_event_or_oversize_body():
    with pytest.raises(InvalidGeminiStream):
        GeminiReportStream().feed(
            b'data: {"event_type":"interaction.completed","interaction":{"status":"incomplete"}}\n\n'
        )
    with pytest.raises(InvalidGeminiStream):
        GeminiReportStream().feed(b"x" * (MAX_STREAM_BYTES + 1))
