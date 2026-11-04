# SmartSol backend and ML setup on Windows

All commands use the project-local virtual environment. Do not use a global
Python package installation.

## Install and verify

```powershell
cd D:\Storage\Codex\SmartSol
.\.venv\Scripts\python.exe -m pip install --upgrade -r backend\requirements.txt
.\.venv\Scripts\python.exe -m pytest backend\tests -q
$env:PYTHONPATH = "$PWD\ml\src"
.\.venv\Scripts\python.exe -m pytest ml\tests -q
```

## Start the local API

```powershell
cd D:\Storage\Codex\SmartSol
.\.venv\Scripts\python.exe -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000
```

Open `http://127.0.0.1:8000/docs` in a browser to inspect the local API.

## Test the endpoints from a second PowerShell window

```powershell
Invoke-RestMethod http://127.0.0.1:8000/health
Invoke-RestMethod http://127.0.0.1:8000/api/v1/models/status
$payload = Get-Content -Raw backend\examples\simulated_session_summary.json
Invoke-RestMethod -Method Post -Uri http://127.0.0.1:8000/api/v1/analyze-session -ContentType 'application/json' -Body $payload
```

The example is deliberately simulated. Its successful response must say
`demonstration_only` and `no_trained_model`.

## Future Flutter connection

Keep Flutter offline by default. Once a visible consent control is added, an
Android emulator can use `http://10.0.2.2:8000`; a real phone on the same Wi-Fi
can use `http://<computer-LAN-IP>:8000`. Use a development-only firewall rule
for that port and never expose the server publicly.
