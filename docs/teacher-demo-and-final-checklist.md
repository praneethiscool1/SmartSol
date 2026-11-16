# SmartSol — teacher demonstration and joint final test

## What to present
SmartSol is an eight-zone smart-insole software prototype. Its software can record a simulated data stream, preserve sessions locally, inspect loading patterns, compare repeated sessions and explain limitations. Physical acquisition and calibration are the next stage; no trained disease model or validated pressure measurement is claimed.

## Seven-minute walkthrough
1. **Purpose and architecture (45 seconds):** Eight insole zones → future ESP32 acquisition → Android local storage and analytics → optional summary-only backend → optional Gemini explanation. Demonstrate the app's visible simulation label.
2. **Guided recording (60 seconds):** Start a steady demo, choose optional context, and record 20–30 seconds. Explain that no walking is needed while simulated. Show live indices, pause/resume, and save.
3. **Evidence (90 seconds):** Open Replay. Compare the time-aligned curves; explain individual cycles, mean and descriptive spread. Select a cycle and jump to its peak. These are algorithm estimates, not laboratory-verified gait phases.
4. **Quality (60 seconds):** Record a packet-gap or saturated-channel scenario. Show why its quality limits baseline eligibility. Do not describe these synthetic scenarios as diseases.
5. **History and privacy (60 seconds):** Compare two sessions and export JSON. Explain that local records work offline. Backend and cloud sharing require separate consent; raw recordings are not sent by the report flow.
6. **Personal reference (45 seconds):** Explain the five-valid-earlier-session rule and same-context filtering. Use recorded examples only; do not claim a baseline if it is unavailable.
7. **Hardware next (60 seconds):** Open the flask icon: Readiness and demo lab. Run the local packet check. Expected result: 3 accepted, 1 missing, 2 rejected. Explain the pending electrical, BLE and calibration gates.

## Install without clearing history
Use PowerShell with the phone connected and authorized:

```powershell
& 'D:\Storage\AndroidSDK\platform-tools\adb.exe' devices -l
& 'D:\Storage\AndroidSDK\platform-tools\adb.exe' install -r 'D:\Storage\Codex\SmartSol\mobile\build\app\outputs\flutter-apk\app-debug.apk'
```

Do not uninstall or clear app data. Version 1.1.0 adds an optional context column to the existing session database; older records keep an empty context.

## Joint phone acceptance checklist
Record actual pass/fail when we test together; these device checks are not implied by unit tests.
- [ ] Existing sessions remain visible after installing over the old APK.
- [ ] Light/dark screens fit the Moto phone; large text remains readable.
- [ ] Guided steady demo records, pauses/resumes and saves successfully.
- [ ] Backgrounding pauses recording; returning requires explicit resume.
- [ ] Replay, cycle selection, overlays and zone switching operate smoothly.
- [ ] Synthetic packet-gap and saturation scenarios produce quality limitations.
- [ ] Same-context valid sessions build a reference only after five earlier sessions; a different scenario does not silently share it.
- [ ] USB disconnected/backend stopped: recording, history and local insights still work.
- [ ] Declining backend/cloud consent sends no report request and leaves local insights available.
- [ ] CSV/JSON share/save works through Android; JSON imports into the Python CLI.
- [ ] Force-stop recovery: record at least 12 seconds, force-stop the app, reopen, save the draft. It is labelled interrupted and excluded from baselines. Up to five seconds since the last successful checkpoint may be missing.
- [ ] Recovery discard confirmation leaves completed history intact.
- [ ] Optional FastAPI report works after ADB reverse; optional Gemini is reported separately from local analysis.

## Optional backend demonstration
```powershell
cd D:\Storage\Codex\SmartSol
& .\.venv\Scripts\python.exe -m uvicorn backend.app.main:app --host 127.0.0.1 --port 8000
# In another PowerShell window:
& 'D:\Storage\AndroidSDK\platform-tools\adb.exe' reverse tcp:8000 tcp:8000
```
Do not expose the server publicly. No Gemini key is placed in the app. If Gemini is unavailable, present the local report and describe the provider status honestly.

## Local export-to-Python demonstration
```powershell
cd D:\Storage\Codex\SmartSol
$env:PYTHONPATH = "$PWD\ml\src"
& .\.venv\Scripts\python.exe -m smartsol_ml 'path-to-export.json' --participant-id demo-participant --output 'data\new-demo-analysis'
```
Choose a new output directory. The command validates frames, retains simulated provenance and produces features; it does not train a model or upload data.

## Honest answers to likely questions
- **Is this measuring pressure now?** No. The app currently displays synthetic normalized indices; real sensors and calibration are pending.
- **Where is the AI?** Local pattern calculations and rule-based explanations are implemented. Gemini can explain a consented simulated summary. A custom trained gait model is future work requiring real datasets and evaluation.
- **Why five sessions?** It is the project's minimum reference-data rule, not a guarantee of statistical or clinical reliability.
- **Why not Bluetooth already?** The app has an acquisition boundary and tested serial decoder. Actual BLE integration requires the agreed firmware protocol and a board to validate it.
