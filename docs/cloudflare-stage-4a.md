# SmartSol Stage 4A staging handoff

The repository is configured for local verification. Keep `workers_dev = false`, `preview_urls = false` and no public route until restricted Stage 4B is approved. A hosted APK requires a real Supabase project and a reachable HTTPS staging hostname.

## Supabase dashboard

1. Create a dedicated staging project. In **Connect** or **Project Settings → API Keys**, copy its Project URL and **publishable** key. The Flutter build intentionally accepts the `sb_publishable_` key format. Keep secret and service-role keys on the server.
2. Under **Authentication → Providers → Email**, enable email/password and keep email confirmation enabled. Disable anonymous sign-ins. For a restricted cohort, disable open sign-up in Auth settings and create or invite only the two approved test accounts under **Authentication → Users**. The APK's Create account action is available when the project's enrollment policy permits it. To test self-service sign-up, use a controlled separate project or enrollment window. Set the Auth Site URL to a trusted HTTPS confirmation landing page. After email confirmation in the browser, return to the APK and sign in. This flow does not require Android deep links. Configure SMTP if confirmation or invite emails need to reach addresses outside Supabase's default sender restrictions.
3. Under **Project Settings → JWT Keys**, create an asymmetric **ECC P-256 (ES256)** signing key and promote it to Current. Set the JWT expiry to 900 seconds. Enable refresh-token rotation. Keep the Auth project dedicated to SmartSol because the Worker uses Supabase's project issuer and standard audience.
4. Fetch the public JWKS over HTTPS at `<project-url>/auth/v1/.well-known/jwks.json`. Set `AUTH_ISSUER` to the exact token issuer expected from that project, normally `<project-url>/auth/v1` with no trailing slash. Set `AUTH_PUBLIC_JWKS` to the JSON document containing the public P-256 signing keys. The Worker requires the token header `alg: ES256` and a matching `kid`, a valid signature, `aud: authenticated` (string or single-element array), `role: authenticated`, `is_anonymous: false`, a UUID `sub`, integer `iat` and `exp`, a lifetime no longer than 3600 seconds, and a valid optional `nbf`. The real account token must pass an authenticated staging request. Do not copy tokens into chat, logs or online decoder tools.
5. To rotate: publish both old and standby public keys in the Worker binding before promoting the new key. Verify the new token, keep the old key through the maximum active token lifetime, and remove it after the overlap. For a compromise, remove the affected public key immediately and require reauthentication. Sign-out revokes the local refresh session. Already-issued access JWTs can remain valid until their expiration.

## Cloudflare configuration for Stage 4B

- Use the checked-in `wrangler.toml`, `pyproject.toml` and `backend/worker.py`. Preserve the `stage3-quota-v1` SQLite Durable Object migration and `GEMINI_QUOTA` / `API_RATE_LIMIT` bindings. The global Gemini cap starts at 5 per minute and per-user at 2 per minute. Health and model/AI status are intentionally unauthenticated and expose only service metadata. Both POST routes require a verified user.
- In the restricted staging deployment configuration, replace the empty `AUTH_ISSUER` and `AUTH_PUBLIC_JWKS` values with the project values. If managing variables in the dashboard, coordinate them with Wrangler deployment so subsequent deploys do not overwrite them with the empty placeholders. Review the existing model, timeout, thinking level and quota settings before deployment. Preserve the configured model.
- Provision `GEMINI_API_KEY` using Cloudflare **Worker → Settings → Variables and Secrets → Add → Secret** (or the interactive `uv run pywrangler secret put GEMINI_API_KEY` for this Worker). Keep it out of Wrangler vars and the APK.
- After explicit Stage 4B approval, attach a dedicated HTTPS staging hostname to the Worker with preview and workers.dev URLs disabled. Restrict the account roster before attaching the route. Keep only approved test users in the Supabase project; enabling open sign-up would defeat that restriction. Use the checked-in quota settings and synthetic sessions for the first cloud tests.
- Build a staging APK on the normal Flutter toolchain with these public defines once the endpoint is configured:

```powershell
flutter build apk --debug --target-platform android-arm64,android-arm `
  --dart-define=SMARTSOL_HOSTED=true `
  --dart-define=SMARTSOL_BACKEND_URL=https://<restricted-staging-hostname> `
  --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co `
  --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key>
```

For the default local app omit those defines. The hosted APK stores the Supabase session in platform secure storage, refreshes near-expiry tokens via the SDK, and sends bearer tokens only on hosted POST requests over HTTPS. Hosted POST redirects are disabled. If an existing session cannot refresh, sign in again before retrying a report.

## Restricted verification

1. Install the hosted APK and sign in with an approved account. Verify analysis acceptance proves the real issuer, audience, expiry, key ID and signature matched. Verify the cloud consent control starts unchecked, analysis requires it, and Gemini separately requires its own consent and a simulated recording.
2. Request a real Gemini explanation. Record only the result and safe error category. Measure Worker CPU separately from network and wall-clock time.
3. Check expired/invalid credentials, refresh, sign-out, quota rejection and offline fallback.
4. Repeat both real operations from an independently installed APK using a second approved account. Run both devices with the user's PC fully off. These checks remain pending until Stage 4B.

## Staging email-code confirmation

The staging Worker serves `GET /auth/confirm` when `SUPABASE_PUBLISHABLE_KEY`
contains the staging project's publishable client key. Keep the signup email
confirmation requirement enabled. In **Authentication → URL Configuration**,
set **Site URL** to the exact staging HTTPS origin plus `/auth/confirm`.

In **Authentication → Email Templates → Confirm sign up**, use this body:

```html
<h2>Confirm your SmartSol email</h2>
<p>Your confirmation code is <strong>{{ .Token }}</strong>.</p>
<p><a href="{{ .SiteURL }}">Open the SmartSol confirmation page</a>.</p>
<p>Enter the email address you signed up with and the code above. Then return to SmartSol and sign in.</p>
<p>If you did not request a SmartSol account, ignore this message.</p>
```

The browser submits the address and code directly to the project's Supabase
verification endpoint when the user presses **Confirm email**. The link does
not carry a code or confirm an account on its own. In the default
`approved_testers` mode, separately list approved tester UIDs on the Worker.

## Automatic access for verified accounts

Set the hosted Worker's non-secret `AUTH_ACCESS_MODE` to `verified_email`
and set `SUPABASE_PUBLISHABLE_KEY` to the project's publishable client key.
Keep email confirmation enabled and anonymous sign-ins disabled in Supabase.
Use custom SMTP for confirmation mail to people outside the project team.

For each protected request, the Worker first verifies the existing signed
JWT. It then asks the configured Supabase Auth project for the signed-in
user, and checks that the returned user ID matches the token and the account
has a confirmed email. User-editable metadata does not grant access. The
lookup receives the signed-in user's token and does not receive any session
summary. If Supabase cannot verify the account, the request fails closed.
The existing ingress limits, per-user Gemini limit, shared Gemini limit,
simulated-data restriction, and separate consent continue to apply.

This policy applies to any verified account in the project's Auth directory.
The APK carries no special proof of membership. The previous tester list is
retained for rollback. Set `AUTH_ACCESS_MODE` back to `approved_testers` to
restore UID-based access without rebuilding the APK.


### Self-service enrollment check

In Supabase, open **Authentication > Emails > SMTP Settings**. Enable custom
SMTP using the host, port and credentials from the team's approved transactional
email provider and a verified sender. Enter the credentials only in Supabase.
Set up sender DNS as required by the provider. Keep **Confirm email** enabled.
The default **Confirm sign up** template is sufficient for the link flow when
the Site URL points to the hosted SmartSol **/auth/confirm** page. Use the newest
email when checking redirects.

Use an inbox outside the Supabase organization and a fresh app install. Verify
that the account cannot sign in until it confirms the email, then sign in and
complete hosted analysis and optional Gemini with their respective consents
while the development laptop is switched off. Use a simulated session. If cloud
requests return an access error after sign-in, check the live Worker's access
mode. The repository's conservative **approved_testers** default must be
overridden to **verified_email** for self-service staging.
