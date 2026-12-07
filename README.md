# SmartSol

**Record a simulated walk and watch how the load moves from heel to toe across eight areas of the foot.** SmartSol is a Flutter Android prototype for a smart insole. You can record, replay and compare walks offline. If you want a second look at a session, you can request a hosted walking report and a separate Gemini explanation.

## What you can do

| Feature | What you see in the app |
| --- | --- |
| Try a walk | Choose **Steady walking**, **Slow walking**, or **More pressure at the front**. The simulator produces the steps; you can try all three while seated. |
| Watch the foot-load map | Follow the inner and outer heel, outer midfoot, three areas under the ball of the foot, big toe and smaller toes as they load and unload. |
| Read a session summary | See estimated steps and cadence, peak load by zone and how long each detected cycle spent loading and unloading. Select one sensor to see its signal over time. |
| Follow the centre of load | Trace where the combined load was concentrated during stance. Compare individual cycles with the average path to see how consistently the simulated foot rolls forward. |
| Replay a recording | Scrub to a moment, step through individual frames or play the walk at half, normal or double speed. |
| Compare sessions and trends | Open two walks side by side to compare regional loading. In Insights, follow changes across recordings. Five eligible sessions in the same walking context establish a personal reference; different demos can have different progress counts. |
| Keep or share a recording | SQLite stores sessions on the phone. Reopen them from History, delete a session, or export CSV or JSON with timestamps and sampling diagnostics for your own analysis. |
| Get a walking report | Sign in and choose whether to send a session summary for rule-based observations, data-quality limitations and next steps. Raw frames stay on the phone during report generation. |
| Ask Gemini to explain | A second consent allows an eligible simulated summary to be explained in plain language. The report identifies the generating model, and you can save the explanation as text for offline viewing. |
| Check the prototype | Settings includes light and dark themes, storage information and a readiness lab. Run a local packet check or paste a capture to inspect the eight raw ADC channels before connecting hardware. |

## Try it

1. Open **SmartSol → Start walking session**, choose **Steady walking**, and record a demo.
2. Open its **Session summary**. Compare the two heel zones with the big toe, then use replay to see when each reaches its peak.
3. Record **More pressure at the front** and compare the two sessions. The change is easiest to see under the ball of the foot and toes.
4. For a cloud explanation, open **Walking report** in a hosted build, sign in, and select the consent for the service you want to use.

<details>
<summary>See the Android prototype</summary>

| Home | Live recording | Session summary |
| --- | --- | --- |
| <img src="screenshots/home_dark.png" width="220" alt="SmartSol home screen in dark mode"> | <img src="screenshots/live_dark.png" width="220" alt="Live simulated foot-load display"> | <img src="screenshots/summary_dark.png" width="220" alt="Recorded session summary"> |

These screenshots show earlier prototype screens. Labels have evolved as the app has been tested.

</details>

## How it works

The simulator targets **50 frames per second**. Each frame carries a sequence number, timestamp and eight load values. The Flutter app records the frames locally, checks timing and estimates loading cycles. Replay uses the recorded sequence, so you can inspect the same step again.

The hosted build uses **Supabase** for account sign-in and **FastAPI on Cloudflare Workers** for reports. The Worker verifies the access token and applies deterministic rules to the session summary. With separate permission it sends approved demo facts to Google, validates the structured response and returns it to the phone. A **Durable Object** coordinates shared and per-account Gemini limits. The hosted backend runs independently of the development laptop.

The staging configuration selects **Gemini 3.5 Flash-Lite** first. On an upstream 503, the Worker can try **Gemini 3.6 Flash** once if time and quota permit. Generating a new cloud report needs connectivity and an available provider. Recording, replay, history and local analytics work offline.

## Reading the measurements

The simulator records load on a **0–100 index**. Demo views map each point to **4 simulated kPa** for visualization. Measuring physical pressure will require calibration of the assembled insole. The centre-of-load path and gait timing are estimates. SmartSol has no clinically validated diagnostic model.

The planned insole uses eight Velostat sensing zones, a multiplexer and an ESP32. The repository includes firmware and bench-validation guidance. Calibration and end-to-end streaming from a physical insole into the app remain hardware milestones.

## Build and explore

| Location | What you’ll find |
| --- | --- |
| [Android app](mobile/) | Flutter screens, simulator, SQLite storage, replay, analytics and exports |
| [Backend](backend/) | FastAPI routes, deterministic analysis, local Uvicorn server, Worker entry point and Gemini adapters |
| [ML workspace](ml/) | Dataset validation, feature extraction and tools for experiments with suitable labelled data |
| [Firmware](firmware/) | ESP32 multiplexed sensor acquisition |
| [Documentation](docs/) | Setup, architecture, data contracts, hardware checks and deployment guides |
| [GitHub Actions](.github/workflows/) | Linux checks for Worker packaging and runtime behaviour |

Start with the [project setup guide](docs/setup.md). For reports, choose the [local Windows backend](docs/windows-backend-setup.md) or the [hosted Android build settings](docs/cloudflare-stage-4a.md). The Android build selects the backend at build time.

For technical detail, read the [architecture](docs/architecture.md), [summary API contract](docs/backend-ml-contract.md), [Cloudflare handover](docs/SmartSol_Cloudflare_Handover.docx) and [Worker configuration](wrangler.toml). For the physical prototype, see the [hardware interface and validation guide](docs/hardware-interface-and-validation.md) and [pressure calibration notes](docs/pressure-kpa-and-pre-hardware-pending.md).

### Android release signing

The source is public. Official release APKs use a private signing key held outside the checkout. A developer can build a debug APK with a local debug key. For a release build, Gradle reads `~/.smartsol-signing/key.properties`, containing `storeFile` (an absolute keystore path with forward slashes), `storePassword`, `keyAlias` and `keyPassword`. Supply your own signing identity when building your own distribution. Keep the official keystore and its passwords together in an encrypted backup. Distributing updates requires retaining that signing identity.

To verify an official APK, run `apksigner verify --print-certs app-release.apk` with Android SDK Build Tools. The release certificate SHA-256 fingerprint is `FE:25:EC:DE:BB:3B:69:0D:5E:98:D7:27:89:84:87:CB:8F:AD:DE:C4:4A:05:9F:EB:E5:92:77:C0:D1:8F:AC:7B`. Ignore case and separators when comparing.

An existing debug-signed installation cannot receive the release APK as an ordinary update. Uninstalling clears local SQLite history; export anything you need to keep before deciding to switch. CSV and JSON exports are for analysis and sharing; this guide does not claim they can restore app history.
