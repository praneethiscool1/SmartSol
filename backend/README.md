# SmartSol FastAPI Backend

This service accepts **summary-only**, consent-gated session measurements. It does not accept raw frame streams, user identifiers, or cloud keys from client devices. It supplies an offline, deterministic rule-bounded response so the Flutter app can continue to work without internet connectivity or Gemini.

For the comprehensive workstation setup guide, see [`docs/setup.md`](../docs/setup.md).  
For the optional, consent-gated Gemini cloud explanation setup, see [`docs/gemini-setup.md`](../docs/gemini-setup.md).

## API Contract

`POST /api/v1/analyze-session` accepts `smartsol.session-summary.v1`.  
The payload must contain all eight named zones, normalized load status, quality flags, provenance, and `consent_to_transmit: true`.

Responses identify the source (`simulated` or `physical_sensor`), the rule engine provenance, uncertainty, limitations, and the fact that no clinical model exists. They never contain a diagnosis or medical treatment advice.

## Run on Windows

From repository root:
```powershell
.\.venv\Scripts\python.exe -m uvicorn backend.app.main:app --app-dir backend --host 127.0.0.1 --port 8000
```

For an Android emulator, connect via `http://10.0.2.2:8000`.  
For a physical phone connected via USB, run `adb reverse tcp:8000 tcp:8000` and connect via `http://127.0.0.1:8000`.
