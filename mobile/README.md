# SmartSol mobile

Android-first Flutter application for the SmartSol research prototype.

## Current MVP

- Runs fully offline with a walking-cycle simulator; it never claims simulated values are sensor measurements.
- Uses the same eight-zone order as the firmware and KiCad schematic.
- Records, pauses, resumes and saves demo sessions in local SQLite only when a session stops.
- Shows a native-drawn, eight-zone foot view, session analytics, local history, session comparison and deterministic insights.
- Keeps real BLE support behind a data-source interface. The BLE adapter is intentionally not implemented until hardware is available.

## Run

```powershell
cd D:\Storage\Codex\SmartSol\mobile
D:\Storage\flutter\bin\flutter.bat pub get
D:\Storage\flutter\bin\flutter.bat run
```

Use an Android emulator or a USB-debugging-enabled Android phone. The app explicitly labels every current session as **DEMO / SIMULATED DATA — NOT REAL SENSOR MEASUREMENTS**.

## Data model

Completed sessions and their compact raw frame history are stored in `smartsol.db` in the Android application's private SQLite directory. Frames have an elapsed timestamp, sequence number and eight normalized load indices (0--100); physical pressure units are deliberately absent. The repository interface is shared by the SQLite implementation and test-only in-memory storage.

See `../docs/architecture.md` for the firmware/BLE data-contract context.

## Local backend development (optional)

The app works completely offline. The SmartSol AI report is an optional,
consent-gated development feature: it sends a completed session **summary** to
the local FastAPI rule engine. It never sends raw frames, the SQLite database,
or personal identity data. Current simulated sessions remain clearly labelled
and the backend response is not Gemini or a trained ML prediction.

Start the backend first:

```powershell
cd D:\Storage\Codex\SmartSol
.\.venv\Scripts\python.exe -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000
```

For the USB-connected Android phone, use ADB reverse while the phone is
connected and USB debugging is authorised:

```powershell
D:\Storage\AndroidSDK\platform-tools\adb.exe reverse tcp:8000 tcp:8000
D:\Storage\AndroidSDK\platform-tools\adb.exe reverse --list
```

The default development URL is `http://127.0.0.1:8000`, which works with that
ADB tunnel. On an Android emulator, start Flutter with
`--dart-define=SMARTSOL_BACKEND_URL=http://10.0.2.2:8000`. A future hosted
backend must use HTTPS and can be selected with the same dart define. Local
cleartext HTTP is enabled only for Android debug builds, never the main/release
manifest.

To use it, open a completed session, choose **Open SmartSol AI report**, check
the backend connection, tick the consent control, then choose **Request backend
analysis**. If the service is unavailable, USB is disconnected, or consent is
declined, the report keeps the existing local analytics and deterministic
insights available.

