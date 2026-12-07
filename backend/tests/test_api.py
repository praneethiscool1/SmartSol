import asyncio

import httpx
import pytest
from pydantic import ValidationError

from backend.app.main import app
from backend.app.schemas.session import MAX_BASELINE_SESSIONS, MAX_DETECTED_CYCLES, ZoneSummary


def _request(method: str, path: str, **kwargs: object) -> httpx.Response:
    async def send() -> httpx.Response:
        transport = httpx.ASGITransport(app=app)
        async with httpx.AsyncClient(
            transport=transport,
            base_url="http://smartsol.test",
        ) as client:
            return await client.request(method, path, **kwargs)

    return asyncio.run(send())


def _payload(*, consent: bool = True, source: str = "simulated") -> dict:
    zones = [
        "heel_medial", "heel_lateral", "midfoot_lateral", "mth1",
        "mth2_3", "mth5", "big_toe", "toes_2_4",
    ]
    return {
        "schema_version": "smartsol.session-summary.v1",
        "consent_to_transmit": consent,
        "data_source": source,
        "pressure_unit_status": "normalized_load_index",
        "session_duration_seconds": 8.5,
        "zone_summaries": [
            {"zone": zone, "average_load_index": 20, "minimum_load_index": 2, "maximum_load_index": 70}
            for zone in zones
        ],
        "regional_load_indices": {"Rearfoot": 20, "Midfoot": 15, "Forefoot": 25},
        "data_quality_flags": ["Simulated normalized indices only"],
        "gait_metrics": {"detected_cycle_count": 6, "estimated_cadence_spm": 110},
    }


def test_health() -> None:
    response = _request("GET", "/health")
    assert response.status_code == 200
    assert response.json()["status"] == "ok"


def test_simulated_analysis_is_explicitly_a_demonstration() -> None:
    response = _request("POST", "/api/v1/analyze-session", json=_payload())
    assert response.status_code == 200
    body = response.json()
    assert body["assessment_status"] == "demonstration_only"
    assert body["model_status"] == "no_trained_model"
    assert any("Simulated data" in item for item in body["limitations"])


def test_analysis_requires_consent() -> None:
    response = _request("POST", "/api/v1/analyze-session", json=_payload(consent=False))
    assert response.status_code == 403


def test_analysis_rejects_incomplete_zone_mapping() -> None:
    payload = _payload()
    payload["zone_summaries"] = payload["zone_summaries"][:-1]
    response = _request("POST", "/api/v1/analyze-session", json=payload)
    assert response.status_code == 422


def test_analysis_rejects_an_unestablished_baseline() -> None:
    payload = _payload()
    payload["baseline_comparison"] = {
        "baseline_session_count": 1,
        "mean_load_percent_difference": 5,
        "mean_load_z_score": 0.3,
        "persistent_deviation_candidate": False,
    }
    response = _request("POST", "/api/v1/analyze-session", json=payload)
    assert response.status_code == 422


def test_model_status_never_claims_a_trained_model() -> None:
    response = _request("GET", "/api/v1/models/status")
    assert response.status_code == 200
    assert response.json()["trained_model_available"] is False


def test_zone_summary_numerical_tolerance() -> None:
    # Within 1e-6 epsilon tolerance should pass without throwing validation error
    summary = ZoneSummary(
        zone="heel_medial",
        minimum_load_index=10.0,
        average_load_index=50.0000000001,
        maximum_load_index=50.0,
    )
    assert summary.average_load_index == 50.0000000001

    # Outside tolerance must fail validation
    with pytest.raises(ValidationError):
        ZoneSummary(
            zone="heel_medial",
            minimum_load_index=10.0,
            average_load_index=50.001,
            maximum_load_index=50.0,
        )



def test_physical_quality_failure_does_not_claim_sufficient_pattern_data():
    payload = _payload(source="physical_sensor")
    payload["data_quality_flags"] = ["Recovered interrupted recording; excluded from personal baselines."]
    response = _request("POST", "/api/v1/analyze-session", json=payload)
    assert response.status_code == 200
    assert response.json()["assessment_status"] == "insufficient_data"


def test_unknown_region_is_rejected():
    payload = _payload()
    payload["regional_load_indices"]["invented_region"] = 10
    response = _request("POST", "/api/v1/analyze-session", json=payload)
    assert response.status_code == 422

def test_validation_does_not_echo_inputs_or_unknown_field_names():
    payload = _payload()
    payload["private_unknown_field"] = "private rejected value"
    payload["regional_load_indices"]["private_region_name"] = "private region value"
    payload["gait_metrics"]["detected_cycle_count"] = "private count value"

    response = _request("POST", "/api/v1/analyze-session", json=payload)
    assert response.status_code == 422
    assert "private" not in response.text
    locations = {tuple(item["loc"]) for item in response.json()["detail"]}
    assert ("body", "<field>") in locations
    assert ("body", "regional_load_indices", "<field>") in locations
    assert ("body", "gait_metrics", "detected_cycle_count") in locations


@pytest.mark.parametrize(("group", "field"), [
    ("gait_metrics", "detected_cycle_count"),
    ("baseline_comparison", "baseline_session_count"),
])
def test_extreme_observation_counts_return_field_errors(group, field):
    payload = _payload()
    payload[group] = {field: 10**600}
    if group == "baseline_comparison":
        payload[group]["mean_load_percent_difference"] = 10
    response = _request("POST", "/api/v1/analyze-session", json=payload)
    assert response.status_code == 422
    assert response.json()["detail"][0]["loc"] == ["body", group, field]


def test_largest_allowed_counts_keep_observations_within_response_schema():
    payload = _payload()
    payload["gait_metrics"]["detected_cycle_count"] = MAX_DETECTED_CYCLES
    payload["baseline_comparison"] = {
        "baseline_session_count": MAX_BASELINE_SESSIONS,
        "mean_load_percent_difference": 1e308,
    }
    response = _request("POST", "/api/v1/analyze-session", json=payload)
    assert response.status_code == 200
    observations = response.json()["observations"]
    assert len(observations) == 3
    assert all(len(observation["message"]) <= 500 for observation in observations)
