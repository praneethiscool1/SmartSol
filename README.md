# SmartSol

SmartSol is a smart-insole research prototype that shows how load moves across eight areas of the foot during a walk. The Android app currently uses simulated sensor data. It records and explains a session on the phone, with optional hosted analysis and Gemini explanations.

## Features at a glance

- Watch a live foot-load map while recording a simulated walk.
- Save sessions offline, replay them, compare walks and export CSV or JSON.
- Explore estimated cadence, loading cycles and how the centre of load moves. Build a personal baseline from five eligible, comparable sessions.
- Request a rule-based walking report from SmartSol’s hosted backend. With separate consent, generate a plain-language Gemini explanation and save it for offline viewing.

## How a walking session works

The Flutter app samples eight simulated zones at a target of 50 frames per second. Two zones cover the heel, one covers the outer midfoot, three cover the ball of the foot, and two cover the big toe and smaller toes. The recording includes timestamps and sequence numbers. SQLite keeps the session history on the device.

The session summary shows regional loading, an estimated centre-of-load trajectory, and the loading and unloading portions of detected cycles. Replay lets you follow the changes frame by frame. Personal comparisons use eligible sessions from the same recording context. For simulated walks, the walking scenario matters, so the baseline count can differ from the total number of saved sessions.

**Reading the units.** The simulator stores load indices on a 0–100 scale. In demo pressure views the app maps each index point to 4 simulated kPa. Physical pressure measurements require calibration of the actual sensor assembly. Gait and centre-of-load estimates are exploratory and have no clinical validation.

## Hosted reports

The hosted Android build signs users in through Supabase and sends an authenticated request over HTTPS to a FastAPI application running on a Cloudflare Python Worker. The phone can request cloud reports while the development laptop is switched off.

| Action in the app | What happens |
| --- | --- |
| Request backend analysis | With consent, the app sends the selected session summary. Deterministic rules produce observations, data-quality limitations and next steps. Raw recordings stay on the phone. |
| Generate Gemini explanation | Separate consent allows the Worker to send approved simulated-session facts to Google. The Worker validates the structured response and returns the explanation with the generating model’s name. |
| Save explanation for offline viewing | Android lets the user save a genuine generated report as a text file that can be reopened without connectivity. |

Staging uses **Gemini 3.5 Flash-Lite** first. If Google returns HTTP 503 and sufficient time and quota remain, the Worker can try **Gemini 3.6 Flash** once. A Cloudflare Durable Object coordinates global and per-account generation limits. The Gemini key stays in a Worker secret. Recording, history and local analytics work offline. New cloud reports depend on connectivity and provider availability.

## Project layout

| Directory | Contents |
| --- | --- |
| [mobile](mobile/) | Flutter Android app, SQLite storage, recording, replay, analytics, authentication and report screens |
| [backend](backend/) | Shared FastAPI routes and schemas, deterministic analysis, local Uvicorn service, Worker entry point and Gemini adapters |
| [ml](ml/) | Python dataset validation, feature extraction and model-development tools. Current reports use deterministic rules and optional Gemini explanations. |
| [firmware](firmware/) | ESP32 firmware for the intended eight-zone Velostat insole and multiplexed ADC readout |
| [docs](docs/) | Setup, architecture, hardware validation, cloud integration and demonstration guides |
| [GitHub Actions](.github/workflows/) | Linux workflows for Worker bundle construction and runtime checks |

## Setup and further reading

For local development, start with the [setup guide](docs/setup.md) and [Windows backend instructions](docs/windows-backend-setup.md). For a hosted APK, use the [hosted build settings](docs/cloudflare-stage-4a.md). The local and hosted builds select their backend at build time.

- [System architecture](docs/architecture.md) and [session summary API contract](docs/backend-ml-contract.md)
- [Cloudflare integration handover for Word](docs/SmartSol_Cloudflare_Handover.docx) and [current Worker configuration](wrangler.toml)
- [Hardware interface and validation](docs/hardware-interface-and-validation.md) and [pressure calibration work](docs/pressure-kpa-and-pre-hardware-pending.md)

The hardware design calls for eight Velostat sensing zones, a multiplexer and an ESP32. Physical calibration, bench validation and end-to-end sensor streaming into the app remain hardware integration milestones.
