# SmartSol Backend and ML Setup on Windows

> [!NOTE]
> A comprehensive setup guide covering Flutter, Android, backend, and testing is available in [`docs/setup.md`](setup.md). For Gemini AI configuration, see [`docs/gemini-setup.md`](gemini-setup.md).

All commands use the project-local virtual environment (`.venv`). Do not use a global Python package installation.

## 1. Install Dependencies & Verify

From the repository root:
```powershell
cd D:\Storage\Codex\SmartSol
.\.venv\Scripts\python.exe -m pip install --upgrade -r backend\requirements.txt
```

Run test suites:
```powershell
$env:PYTHONPATH=".;backend;ml\src"
.\.venv\Scripts\python.exe -m pytest backend\tests ml\tests -q
```
*Expected: 22 passed.*

## 2. Start the Local API

```powershell
.\.venv\Scripts\python.exe -m uvicorn backend.app.main:app --app-dir backend --host 127.0.0.1 --port 8000
```

Open `http://127.0.0.1:8000/docs` in a browser to inspect the interactive OpenAPI / Swagger specification.

## 3. Test Endpoints

In a separate PowerShell terminal:
```powershell
# Health check
Invoke-RestMethod http://127.0.0.1:8000/health

# Model status check
Invoke-RestMethod http://127.0.0.1:8000/api/v1/models/status

# Analyze session summary
$payload = Get-Content -Raw backend\examples\simulated_session_summary.json
Invoke-RestMethod -Method Post -Uri http://127.0.0.1:8000/api/v1/analyze-session -ContentType 'application/json' -Body $payload
```

## 4. Flutter Phone / Emulator Connection

- **Android Emulator:** Uses `http://10.0.2.2:8000` to reach the workstation host.
- **Physical Phone via USB:** Forward port 8000 using ADB:
  ```powershell
  adb reverse tcp:8000 tcp:8000
  ```
  The app then accesses `http://127.0.0.1:8000` directly through the USB tunnel.
