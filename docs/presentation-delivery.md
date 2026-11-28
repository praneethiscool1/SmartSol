# SmartSol presentation checklist

## Prepare the phone

- Install the APK that matches the intended mode. A local presentation APK shows on-device features. Use the hosted APK for cloud reports once staging has passed a real smoke test.
- Before the presentation, sign in with an approved staging tester account. Add a second tester to verify independent installations.
- Keep one saved simulated session available so replay and local history can be shown even if the venue network fails.

## Present SmartSol

1. On Home, choose **Start walking session**, then **Start simulated session**. Let it record for 15–20 seconds while showing the eight zones and the changing load map.
2. Choose **Stop & save**. Show the zone summaries, gait analytics, and estimated centre-of-load (CoL) path. Use **Replay session recording** to show how the recorded sequence changes over time.
3. With the verified hosted APK, open **AI report** and consent to sending the session summary to SmartSol. Tap **Request backend analysis** and read the deterministic report.
4. Give separate Gemini consent and tap **Generate Gemini explanation**. Let the report identify this as a simulated session. If the hosted service is unavailable, continue the demonstration with local summaries and saved history.
5. Reopen **History**, open the recorded session, and restart the app before showing it again. Demonstrate CSV or JSON export if time permits.

## Explain what the results mean

SmartSol is a smart-insole software prototype intended for eight sensing zones. The current demonstration uses simulated recordings. Load indices are normalized to 0–100. Where the app shows demo kPa, it applies a display scale to those indices. The values are uncalibrated estimates for the simulation.

CoL is an estimated load trajectory. Gait analytics are heuristic, with no clinical validation. The personal baseline requires at least five eligible sessions. Gemini explains an approved simulated summary and provides no diagnosis. The demonstration makes no claim of working Velostat or ESP32 hardware.

## Before enabling hosted reports

- Confirm that the active Supabase issuer resolves and its public JWKS has the ES256 keys used by staging accounts. Use the public Supabase project URL and publishable client key in Flutter.
- Configure `AUTH_ALLOWED_SUBJECTS` for the approved accounts in restricted staging. The Worker takes identity from verified JWTs. Include overlapping public keys before rotating a signing key, then remove the retired public key after the cutover.
- Confirm the actual Cloudflare Workers plan and the Gemini project's billing and quota. Start the Worker without a Gemini secret and verify the HTTPS route, authentication, and deterministic analysis. Keep FastAPI docs and Version URLs disabled.
- Enter `GEMINI_API_KEY` through the Worker’s secure secret interface after the mocked runtime tests pass. Use one consented simulated session to verify the real provider before demonstrating it. The Worker sends neither raw frames nor personal baseline aggregates to hosted Gemini.
