import subprocess
import sys

from fastapi.testclient import TestClient

from backend.app.factory import create_app
from backend.app.main import app as local_app
from backend.tests.test_api import _payload


def test_worker_entrypoint_avoids_local_imports():
    script = """
import sys
from types import ModuleType
import fastapi

blocked = {
    'google.genai', 'httpx', 'uvicorn', 'numpy', 'pandas', 'scipy',
    'sklearn', 'dotenv', 'threading', 'backend.app.core.config',
    'backend.app.services.gemini_service', 'app.core.config', 'app.services.gemini_service',
}

class ImportGuard:
    def find_spec(self, fullname, path=None, target=None):
        if any(fullname == name or fullname.startswith(name + '.') for name in blocked):
            raise AssertionError(f'Worker imported {fullname}')

sys.meta_path.insert(0, ImportGuard())
workers = ModuleType('workers')
workers.DurableObject = object
workers.Response = object
workers.Request = object
workers.WorkerEntrypoint = object
workers.asgi = object
sys.modules['workers'] = workers

sys.path.insert(0, 'backend')
from worker import Default, app
assert issubclass(Default, workers.WorkerEntrypoint)
assert not app.state.explanation_provider.status().configured
"""
    result = subprocess.run(
        [sys.executable, "-B", "-c", script], capture_output=True, text=True
    )
    assert result.returncode == 0, result.stderr


def test_provider_free_app_matches_local_deterministic_contract():
    worker = TestClient(create_app())
    local = TestClient(local_app)
    for path in ("/health", "/api/v1/models/status"):
        actual = worker.get(path)
        assert actual.status_code == 200
        assert actual.json() == local.get(path).json()
    status = worker.get("/api/v1/ai/status")
    assert status.status_code == 200
    assert status.json()["configured"] is False
    url = "/api/v1/analyze-session"
    actual = worker.post(url, json=_payload())
    assert actual.status_code == 200
    assert actual.json() == local.post(url, json=_payload()).json()


def test_worker_explanation_checks_consent_and_provenance_before_unavailable():
    client = TestClient(create_app())
    path = "/api/v1/ai/explain-session"
    for session, cloud_consent in (
        (_payload(consent=False), True),
        (_payload(), False),
        (_payload(source="physical_sensor"), True),
    ):
        response = client.post(path, json={
            "session_summary": session, "consent_to_cloud_processing": cloud_consent,
        })
        assert response.status_code == 403
    response = client.post(path, json={
        "session_summary": _payload(), "consent_to_cloud_processing": True,
    })
    assert response.status_code == 503
