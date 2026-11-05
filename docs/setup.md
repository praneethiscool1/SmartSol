# SmartSol Developer Setup & Installation Guide

This guide provides reproducible, verified instructions for setting up, configuring, testing, and running the SmartSol development environment on Windows (and Linux/macOS equivalents).

---

## Prerequisites

Before starting, ensure the following tools are installed on your workstation:

| Requirement | Recommended Version | Verification Command |
| :--- | :--- | :--- |
| **Python** | 3.11, 3.12, or 3.14 | `python --version` |
| **Flutter SDK** | 3.13.5 or newer (Dart 3.x) | `flutter --version` |
| **Android SDK & Build Tools** | Android SDK 34 / 35 | `adb --version` |
| **Git** | 2.40+ | `git --version` |

Run the Flutter health check:
```powershell
flutter doctor
```
Ensure that Android toolchain and connected devices/emulators report healthy status.

---

## 1. Repository Setup

Clone or open the repository root:
```powershell
cd D:\Storage\Codex\SmartSol
```

---

## 2. Python Backend & ML Environment Setup

The backend and machine learning pipelines use a dedicated Python virtual environment located at `.venv` in the repository root.

### A. Create Virtual Environment
```powershell
python -m venv .venv
```

### B. Activate Virtual Environment
On Windows PowerShell:
```powershell
.\.venv\Scripts\Activate.ps1
```
*(If script execution is restricted, run `Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope Process` first, or directly use `.\.venv\Scripts\python.exe`.)*

### C. Install Dependencies
```powershell
.\.venv\Scripts\python.exe -m pip install --upgrade pip
.\.venv\Scripts\python.exe -m pip install -r backend\requirements.txt
```

This installs FastAPI, Uvicorn, Pydantic, NumPy, Pandas, SciPy, Scikit-learn, Google GenAI SDK, and pytest.

---

## 3. Backend & Gemini Configuration

### A. Create Local `.env` File
Copy the example environment template in the `backend/` directory:
```powershell
Copy-Item backend\.env.example backend\.env
```

### B. Configure Environment Variables
Open `backend\.env` in an editor. The default contents:
```ini
SMARTSOL_HOST=0.0.0.0
SMARTSOL_PORT=8000
SMARTSOL_REQUEST_TIMEOUT_SECONDS=10
SMARTSOL_MAX_ANALYSES_PER_MINUTE=30
GEMINI_API_KEY=
GEMINI_MODEL=gemini-3.6-flash
GEMINI_REQUEST_TIMEOUT_SECONDS=60
GEMINI_MAX_REQUESTS_PER_MINUTE=5
GEMINI_MAX_OUTPUT_TOKENS=2048
GEMINI_THINKING_LEVEL=low
```

- **`GEMINI_API_KEY`:** Optional. To test Gemini explanations, paste your Google AI Studio API key here. If left blank, local analysis and rule engines remain fully operational offline.
- **`GEMINI_MODEL`:** Defaults to `gemini-3.6-flash`. Do not modify this default.
- **Security Check:** `backend/.env` is strictly excluded in `.gitignore`. Never commit API keys or push `.env` to Git.

### C. Start the Local FastAPI Backend Server
```powershell
.\.venv\Scripts\python.exe -m uvicorn backend.app.main:app --app-dir backend --host 127.0.0.1 --port 8000 --reload
```

### D. Verify Backend Health
In a separate terminal, test the endpoints:
```powershell
# Health check
Invoke-RestMethod http://127.0.0.1:8000/health

# Model status check
Invoke-RestMethod http://127.0.0.1:8000/api/v1/models/status

# Gemini status check (safe; does not reveal API key)
Invoke-RestMethod http://127.0.0.1:8000/api/v1/ai/status
```
Interactive OpenAPI documentation is available at: [http://127.0.0.1:8000/docs](http://127.0.0.1:8000/docs).

---

## 4. Run Automated Tests

### A. Backend & ML Pytest Suite
Run the test suite verifying REST API contracts, offline fallbacks, and ML pipelines:
```powershell
$env:PYTHONPATH=".;backend;ml\src"; .\.venv\Scripts\python.exe -m pytest backend/tests ml/tests
```
*Expected: 17 passed.*

### B. Flutter Static Analysis
Navigate to the `mobile/` directory:
```powershell
cd mobile
flutter analyze
```
*Expected: No issues found!*

### C. Full Flutter Test Suite
Execute all unit and widget tests:
```powershell
flutter test
```
*Expected: All 138 tests passed across 19 test files.*

---

## 5. Mobile Application Setup & Run

### A. Android Device Configuration

#### Option 1: Physical Phone (e.g. Motorola Moto G57 Power)
1. Enable **Developer Options** and turn on **USB Debugging** on the Android device.
2. Connect the phone to your PC via USB cable and authorize debugging.
3. Verify connection:
   ```powershell
   adb devices
   ```
4. **Port Forwarding for Local Backend:** To allow the phone to communicate with your workstation's local FastAPI server:
   ```powershell
   adb reverse tcp:8000 tcp:8000
   ```
   *(This routes `http://127.0.0.1:8000` on the phone directly to port 8000 on your PC!)*

#### Option 2: Android Emulator
- Launch an Android Virtual Device (AVD) from Android Studio.
- The emulator accesses your workstation backend automatically via `http://10.0.2.2:8000`.

### B. Launch App in Development Mode
From the `mobile/` directory:
```powershell
flutter run
```
To run on a specific device ID:
```powershell
flutter run -d <device-id>
```

---

## 6. Building and Installing the Android APK

### A. Build Debug APK
From the `mobile/` directory:
```powershell
flutter build apk --debug
```
*Output artifact:* `mobile/build/app/outputs/flutter-apk/app-debug.apk`

### B. Install APK on Connected Phone
```powershell
adb install -r build\app\outputs\flutter-apk\app-debug.apk
```

---

## 7. Troubleshooting Common Setup Issues

| Problem | Cause | Solution |
| :--- | :--- | :--- |
| **`adb reverse` connection refused** | Backend server is not running on port 8000. | Start Uvicorn before running the app: `python -m uvicorn backend.app.main:app ...` |
| **AI report shows "Backend offline"** | Port forwarding lost after USB disconnect. | Re-run: `adb reverse tcp:8000 tcp:8000`. |
| **`Activate.ps1` cannot be loaded** | PowerShell execution policy restriction. | Run: `Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope Process`. |
| **Flutter tests fail with missing dependencies** | Pub packages need resolving. | Run: `flutter pub get` inside `mobile/`. |
| **Gemini reports `403` or `503`** | `GEMINI_API_KEY` missing or invalid in `backend/.env`. | Verify key at [Google AI Studio](https://aistudio.google.com/apikey) and re-check `GET /api/v1/ai/status`. |
