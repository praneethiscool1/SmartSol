# Gemini explanations for SmartSol (development phase)

SmartSol's local analytics and rule-engine report work without Gemini. Gemini is an optional cloud service that turns a **validated simulated session summary** into plain-language educational text. It is not a diagnosis, measurement, or trained ML prediction.

## 1. Get an API key

1. Open [Google AI Studio](https://aistudio.google.com/apikey).
2. Create an API key for a project you control.
3. Do not paste that key into Flutter, ChatGPT, source code, or a Git-tracked file.

## 2. Configure the local backend

Open `D:\Storage\Codex\SmartSol\backend\.env` in a local editor and set only the value after `GEMINI_API_KEY=`:

```text
GEMINI_API_KEY=your_key_here
GEMINI_MODEL=gemini-3.6-flash
```

The `.env` file is ignored by Git. `GEMINI_MODEL` is configurable, but this phase starts with the stable `gemini-3.6-flash` model. Never share the completed `.env` file.

## 3. Start FastAPI

In Windows PowerShell:

```powershell
cd D:\Storage\Codex\SmartSol
& .\.venv\Scripts\python.exe -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000
```

Check configuration without exposing the key:

```powershell
Invoke-RestMethod http://127.0.0.1:8000/api/v1/ai/status
```

`configured: true` confirms the backend loaded a non-empty key. It does not claim the selected model is accessible yet.

## 4. Connect the Moto G57 Power

With USB debugging enabled and the phone connected:

```powershell
D:\Storage\AndroidSDK\platform-tools\adb.exe devices
D:\Storage\AndroidSDK\platform-tools\adb.exe reverse tcp:8000 tcp:8000
cd D:\Storage\Codex\SmartSol\mobile
D:\Storage\flutter\bin\flutter.bat run
```

The phone uses `http://127.0.0.1:8000` through ADB reverse. An Android emulator normally uses `http://10.0.2.2:8000`; a hosted backend must use its own HTTPS URL through `--dart-define=SMARTSOL_BACKEND_URL=...`.

## 5. Test Gemini once, deliberately

1. Start a simulated session and save it.
2. Open its **SmartSol AI report**.
3. First allow local backend analysis, then request the normal backend report.
4. Read the separate Gemini consent statement and tick it only if you agree.
5. Select **Generate Gemini explanation**.

A successful response is the controlled real model-access check for the configured API key and `GEMINI_MODEL`. The screen labels it as Gemini-generated and simulated. If it fails, the normal local report remains available.

## Privacy, use, and limits

- This phase sends simulated summaries only. Physical sensor sessions are rejected before any Gemini call.
- The backend sends eight-zone normalized indices, duration, quality flags, optional validated gait/baseline metrics, and the existing rule-engine report. It does not send raw frames, names, phone numbers, device identifiers, or API keys.
- The Interactions API call uses `store=false`, a 20-second timeout, a 700-token output limit, and a local five-request-per-minute limit by default.
- Inspect usage and quota in [Google AI Studio Usage](https://aistudio.google.com/usage). A quota or provider error is shown safely; no key is returned to Flutter.
- You can leave Gemini unconfigured or decline consent. SmartSol continues with local analytics and the backend rule engine.

## API endpoints

- `GET /api/v1/ai/status` — reports configuration state and model name without exposing the key.
- `POST /api/v1/ai/explain-session` — requires existing local-backend consent, separate cloud-processing consent, and a validated simulated session summary.

The endpoint does not accept raw sensor frames or arbitrary user medical claims. It calculates the rule-engine report again from the validated summary before asking Gemini for a structured explanation.
