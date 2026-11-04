# SmartSol FastAPI backend

This service accepts **summary-only**, consent-gated session measurements. It
does not accept raw frame streams, user identifiers, or a Gemini key in this
phase. It supplies an offline, rule-bounded response so the Flutter app can
continue to work without Gemini.

For the optional, consent-gated Gemini explanation setup, see
[`docs/gemini-setup.md`](../docs/gemini-setup.md). Gemini is configured only
on the backend through the ignored `backend/.env` file and is limited to
simulated demonstration summaries in this development phase.

## Contract

`POST /api/v1/analyze-session` accepts `smartsol.session-summary.v1`.
The payload must contain all eight named zones, normalized or calibrated unit
status, quality flags, provenance, and `consent_to_transmit: true`.

Responses identify the source (`simulated` or `physical_sensor`), the rule
engine provenance, uncertainty, limitations, and the fact that no trained
model exists. They never contain a diagnosis or medication advice.

## Run on Windows

```powershell
cd D:\Storage\Codex\SmartSol
.\.venv\Scripts\python.exe -m uvicorn backend.app.main:app --app-dir backend --host 0.0.0.0 --port 8000
```

For an Android emulator, use `http://10.0.2.2:8000`. For a phone on the same
Wi-Fi network, use `http://<your-computer-LAN-IP>:8000` only after adding an
explicit user-consent flow in Flutter and allowing the port through Windows
Firewall. Do not expose this development server to the public internet.
