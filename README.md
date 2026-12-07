<div align="center">

# SmartSol

**See how a step rolls from heel to toe.**

An Android smart-insole prototype that turns eight simulated sensor readings into a moving foot map. Record a walk, slow it down, and see what changes when more weight lands on the front of the foot.

[Explore the Android app](mobile/) · [Try a demo](#try-a-demo) · [How it is built](#how-it-is-built)

</div>

---

| Home | A walk in progress | After the walk |
|:---:|:---:|:---:|
| <img src="screenshots/home_dark.png" width="195" alt="SmartSol home screen"> | <img src="screenshots/live_dark.png" width="195" alt="Foot map during a simulated walk"> | <img src="screenshots/summary_dark.png" width="195" alt="Summary of a recorded session"> |

*Screens from an earlier Android build.*

## What it does

| Feature | In the app |
| --- | --- |
| **Three ways to walk** | Try steady walking, slower steps, or a walk that puts more pressure on the front of the foot. You can run each demo while seated. |
| **Live foot map** | Watch eight areas light up across the heel, midfoot, ball of the foot and toes. A centre-of-load trace shows where the load concentrates as the step progresses. |
| **A closer look at each step** | See estimated steps and cadence, time spent loading and unloading, and peak load by zone. Pick a zone to follow its signal through the recording. |
| **Replay controls** | Pause on a step, move forward one frame, or replay the whole walk at half, normal or double speed. |
| **Walks side by side** | Compare where the load landed in two sessions and follow trends in Insights. Five valid sessions from the same walking context establish a personal baseline. |
| **Offline history** | Record and reopen walks on your phone without an account. Export timestamped sensor data as CSV or JSON, or delete a recording from History. |
| **Optional walking reports** | Sign in and choose to share a session summary for a rule-based report. Give separate permission to ask Gemini for a plain-language explanation of a simulated walk, then save it as text to read offline. |
| **Hardware readiness lab** | Run a packet check or paste an eight-channel capture to inspect raw ADC readings. Settings also shows local storage use and lets you choose a light or dark theme. |

## Try a demo

Choose **Start walking session → Steady walking** and save a recording. In **Session summary**, replay a step slowly and watch the heel load before the toes. Then record **More pressure at the front** and compare the two walks. Look at the ball of the foot first: that is where the second demo changes the pattern.

To run the app from source, follow the [setup guide](docs/setup.md). The optional reporting service supports a [hosted Android build](docs/cloudflare-stage-4a.md) or a [local backend on Windows](docs/windows-backend-setup.md).

## How it is built

The **Flutter** app samples eight simulated zones at a target of **50 frames per second**. It saves each frame in **SQLite**, so replay can revisit the same instant you saw on the live map.

For a hosted report, **Supabase** signs the user in and a **FastAPI** service on **Cloudflare Workers** analyses the selected summary. Raw recordings stay on the phone during report generation. For a Gemini explanation, the Worker sends approved demo facts to Google and checks the response before displaying it. The hosted build works independently of the development laptop.

| Code | Purpose |
| --- | --- |
| [mobile](mobile/) | Android screens, recording, analysis, replay and export |
| [backend](backend/) | Walking report rules, authentication and Gemini integration |
| [ml](ml/) | Dataset validation, feature extraction and model experiments |
| [firmware](firmware/) | ESP32 acquisition code for the planned eight-zone Velostat insole |
| [docs](docs/) | Hardware design, software architecture and build guides |
| [GitHub Actions](.github/workflows/) | Worker packaging and runtime checks |

## What is simulated today

- **Pressure.** Demo views convert a 0–100 load index into 0–400 simulated kPa. Physical pressure measurements require calibration of the assembled insole. [Hardware validation](docs/hardware-interface-and-validation.md) · [Calibration notes](docs/pressure-kpa-and-pre-hardware-pending.md)
- **Gait.** Cadence, loading phases and the centre-of-load path are estimates. The prototype has no clinically validated diagnostic model. Live streaming from the physical insole remains a hardware milestone.
- **Cloud availability.** New cloud reports require internet access. Gemini explanations also depend on provider availability and quota. Recording, replay and local insights work offline.

<details>
<summary>Technical references and Android release signing</summary>

Staging uses Gemini 3.5 Flash-Lite first. If Google returns HTTP 503, the Worker can try Gemini 3.6 Flash once when time and quota permit. A Durable Object coordinates shared and per-account generation limits. [Worker configuration](wrangler.toml) · [API contract](docs/backend-ml-contract.md) · [Architecture](docs/architecture.md) · [Cloudflare handover](docs/SmartSol_Cloudflare_Handover.docx)

The source is public. Official release APKs use a private signing key held outside the checkout. A developer can build a debug APK with a local debug key. For a release build, Gradle reads `~/.smartsol-signing/key.properties`, containing `storeFile` (an absolute keystore path with forward slashes), `storePassword`, `keyAlias` and `keyPassword`. Supply your own signing identity when building your own distribution. Keep the official keystore and its passwords together in an encrypted backup. Distributing updates requires retaining that signing identity.

To verify an official APK, run `apksigner verify --print-certs app-release.apk` with Android SDK Build Tools. The release certificate SHA-256 fingerprint is `FE:25:EC:DE:BB:3B:69:0D:5E:98:D7:27:89:84:87:CB:8F:AD:DE:C4:4A:05:9F:EB:E5:92:77:C0:D1:8F:AC:7B`. Ignore case and separators when comparing.

An existing debug-signed installation cannot receive the release APK as an ordinary update. Uninstalling clears local SQLite history; export anything you need to keep before deciding to switch. CSV and JSON exports are for analysis and sharing; this guide does not claim they can restore app history.

</details>
