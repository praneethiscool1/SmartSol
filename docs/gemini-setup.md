# Gemini Explanations Configuration & Privacy Guide

SmartSol's deterministic local analytics, Centre-of-Load calculations, and backend rule engine function entirely without cloud connectivity. Google Gemini is an **optional** cloud explanation service that translates validated simulated session summaries into plain-language educational feedback.

> [!IMPORTANT]
> **Safety & Medical Disclaimer**  
> Gemini outputs are for educational explanation only. They are **not** clinical diagnoses, medical assessments, or treatment plans. Gemini access is strictly restricted to **simulated demonstration sessions**; physical hardware sessions are rejected before any cloud transmission.

---

## 1. Environment Configuration Overview

All Gemini configuration is managed on the local FastAPI backend. **Never embed API keys in Flutter or client code.**

### Environment Variables Reference

| Variable | Required | Default | Purpose |
| :--- | :---: | :--- | :--- |
| `GEMINI_API_KEY` | Optional | *Empty* | Your Google AI Studio API key. If omitted, SmartSol operates completely offline using local rule engines. |
| `GEMINI_MODEL` | Optional | `gemini-3.6-flash` | The Gemini model identifier. The application is configured and verified with `gemini-3.6-flash`. |
| `GEMINI_REQUEST_TIMEOUT_SECONDS` | Optional | `60` | Upstream HTTP timeout for the Gemini Interactions API request. |
| `GEMINI_MAX_REQUESTS_PER_MINUTE`| Optional | `5` | Local rate-limiting to protect developer quota. |
| `GEMINI_MAX_OUTPUT_TOKENS` | Optional | `2048` | Maximum output token ceiling for structured JSON response. |
| `GEMINI_THINKING_LEVEL` | Optional | `low` | Model thinking level parameter (`low` for responsive structured JSON). |

---

## 2. Step-by-Step Setup

### Step 1: Obtain a Gemini API Key
1. Visit [Google AI Studio](https://aistudio.google.com/apikey).
2. Create or copy an API key associated with your Google Cloud / Google AI project.
3. Keep this key confidential. Do not commit it to version control.

### Step 2: Configure `backend/.env`
In your local repository, create or edit `backend/.env` (copied from `backend/.env.example`):

```ini
# backend/.env
SMARTSOL_HOST=0.0.0.0
SMARTSOL_PORT=8000
SMARTSOL_REQUEST_TIMEOUT_SECONDS=10
SMARTSOL_MAX_ANALYSES_PER_MINUTE=30

GEMINI_API_KEY=your_actual_api_key_here
GEMINI_MODEL=gemini-3.6-flash
GEMINI_REQUEST_TIMEOUT_SECONDS=60
GEMINI_MAX_REQUESTS_PER_MINUTE=5
GEMINI_MAX_OUTPUT_TOKENS=2048
GEMINI_THINKING_LEVEL=low
```

> [!TIP]
> **Git Protection Confirmed:**  
> Both `.env` and `backend/.env` are explicitly excluded by `.gitignore`. You can verify this by running:
> ```powershell
> git check-ignore backend/.env
> ```

### Step 3: Start the Backend & Verify Health
Start the FastAPI backend:
```powershell
.\.venv\Scripts\python.exe -m uvicorn backend.app.main:app --app-dir backend --host 127.0.0.1 --port 8000
```

Verify that the backend recognizes the key without exposing it:
```powershell
Invoke-RestMethod http://127.0.0.1:8000/api/v1/ai/status
```
*Expected response:*
```json
{
  "configured": true,
  "model": "gemini-3.6-flash",
  "detail": "Gemini is configured for simulated demonstration summaries only."
}
```

---

## 3. Privacy, Consent, and Data Boundaries

SmartSol enforces a strict privacy firewall between client data and cloud processing:

```mermaid
flowchart TD
    RawData["Raw Sensor Frames (50 Hz)\n• Sequences, Timestamps\n• 8-Zone Discrete Readings"]
    MobileStore[("Local SQLite Database\n(Schema v3)")]
    SummaryMetrics["Session Summary Metrics\n• 8-Zone Averages\n• Step Count & Cadence\n• Stance Durations"]
    LocalBackend["FastAPI Backend\n(Deterministic Rule Engine)"]
    GeminiCloud["Google Gemini API\n(gemini-3.6-flash)"]

    RawData --> MobileStore
    MobileStore --> SummaryMetrics

    SummaryMetrics -->|User Consent 1:\n'Analyze with local backend'| LocalBackend
    RawData -.-x|NEVER TRANSMITTED| LocalBackend

    LocalBackend -->|User Consent 2:\n'Explain with Gemini Cloud AI'\n+ SIMULATED ONLY CHECK| GeminiCloud
    SummaryMetrics -.-x|REJECTED IF PHYSICAL| GeminiCloud
```

### Safety & Isolation Rules
1. **Zero Raw Frames:** Raw time-series frames ($1,700+$ samples per 35s session) remain strictly on the phone. Only high-level summary metrics (mean zone loads, cadence, step count) are passed to the backend.
2. **Double-Consent Architecture:**
   - *Consent Level 1 (`consent_to_transmit`):* Transmits summary metrics to the local FastAPI backend.
   - *Consent Level 2 (`consent_to_cloud_processing`):* Separate explicit checkbox in the UI before calling Gemini.
3. **Simulated Data Restriction:** The endpoint `POST /api/v1/ai/explain-session` verifies `data_source == "simulated"`. Physical recordings trigger an immediate `403 Forbidden` rejection before any network call to Google.
4. **No Training Retention (`store=false`):** Calls to the Gemini Interactions API explicitly set `store=False`, ensuring user session summaries are not stored or used to train Google models.
5. **Zero PII:** Summaries contain no names, IP addresses, device identifiers, or GPS coordinates.

---

## 4. Testing the Gemini Flow from Mobile

1. Launch the Android app (`flutter run`) with port forwarding enabled (`adb reverse tcp:8000 tcp:8000`).
2. Start and complete a simulated walking session (e.g., 30+ seconds).
3. On the **Session Summary** screen, tap **AI report**.
4. Tap **Request local backend analysis** (Consent Level 1).
5. Tick the **Send summary to Google Gemini** checkbox (Consent Level 2).
6. Tap **Generate Gemini explanation**.
7. The app displays structured educational sections (Key Observations, Biomechanical Context, Things to Monitor) clearly badged as *Gemini-generated* and *Simulated Demonstration*.
