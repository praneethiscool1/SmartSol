"""Browser confirmation for staging sign-ups without single-use email links."""

import base64
import hashlib
from html import escape
import re

from fastapi import APIRouter, Request
from starlette.responses import HTMLResponse

router = APIRouter()

SCRIPT = """
const form = document.getElementById('confirmation');
const message = document.getElementById('message');
const button = document.getElementById('submit');
const email = form.elements.email;
const code = form.elements.code;

function showMessage(tone, title, detail) {
  message.dataset.tone = tone;
  document.getElementById('message-title').textContent = title;
  document.getElementById('message-detail').textContent = detail;
  message.hidden = false;
}
function showReturn(tone, title, detail) {
  form.hidden = true;
  showMessage(tone, title, detail);
  message.focus();
}

const query = new URLSearchParams(location.search);
const fragment = new URLSearchParams(location.hash.slice(1));
const hasError = [query, fragment].some(params => params.has('error') || params.has('error_code'));
const hasReturn = fragment.has('access_token') || query.has('code');
if (hasError || hasReturn) {
  history.replaceState(null, '', location.pathname);
  if (hasError) {
    showReturn('error', 'This email link couldn’t be used',
      'Open SmartSol and try signing in. If it still asks for confirmation, use the most recent confirmation email.');
  } else {
    showReturn('success', 'Return to SmartSol',
      'Open the app and sign in with the same email address and password you used to create your account.');
  }
}

form.addEventListener('submit', async (event) => {
  event.preventDefault();
  if (form.hidden || button.disabled) return;
  const address = email.value.trim();
  const token = code.value.trim();
  if (!address || !/^[0-9]{6,10}$/.test(token)) {
    showMessage('error', 'Check the confirmation code',
      'Enter the numeric code exactly as shown in your latest SmartSol email.');
    code.focus();
    return;
  }
  button.disabled = true;
  button.textContent = 'Confirming…';
  form.setAttribute('aria-busy', 'true');
  message.hidden = true;
  try {
    const response = await fetch(form.dataset.verify, {
      method: 'POST',
      headers: {'Content-Type': 'application/json', 'apikey': form.dataset.key},
      body: JSON.stringify({email: address, token, type: 'email'}),
      credentials: 'omit',
      redirect: 'error',
      cache: 'no-store',
    });
    if (response.ok) {
      form.reset();
      showReturn('success', 'Email confirmed',
        'You can close this page. Open the SmartSol app and sign in with your email and password.');
    } else if (response.status === 429) {
      showMessage('error', 'Too many attempts', 'Wait a few minutes before trying again.');
    } else {
      showMessage('error', 'That code couldn’t be verified',
        'Check your email address and use the code from the most recent message.');
      code.focus();
    }
  } catch (_) {
    showMessage('error', 'Connection interrupted', 'Check your internet connection and try again.');
  } finally {
    button.disabled = false;
    button.textContent = 'Confirm email';
    form.removeAttribute('aria-busy');
  }
});
"""
STYLE = """
:root {
  color-scheme: dark;
  font-family: "Segoe UI", system-ui, sans-serif;
  color: #edf5fb;
  background: #08111d;
  font-synthesis: none;
}
* { box-sizing: border-box; }
[hidden] { display: none !important; }
body {
  min-height: 100vh;
  margin: 0;
  display: grid;
  place-items: center;
  padding: 32px 20px;
  background: radial-gradient(ellipse at 12% 0%, #163645 0%, transparent 54%), #08111d;
}
main {
  width: min(940px, 100%);
  display: grid;
  grid-template-columns: .92fr 1.08fr;
  border: 1px solid #30475a;
  border-radius: 26px;
  overflow: hidden;
  background: #101e2c;
  box-shadow: 0 24px 84px #0008;
}
.intro {
  padding: 40px;
  background: linear-gradient(155deg, #153948, #102434 65%, #0c2030);
}
.brand { display: flex; align-items: center; gap: 12px; font-size: 1.15rem; font-weight: 700; }
.mark {
  width: 34px;
  height: 34px;
  display: grid;
  grid-template-columns: repeat(2, 5px);
  place-content: center;
  gap: 3px;
  border: 1px solid #5b9ea4;
  border-radius: 11px;
  background: #22535e;
  flex: none;
}
.mark i { width: 5px; height: 5px; border-radius: 50%; background: #a5f6df; }
h1 { margin: 42px 0 14px; max-width: 13ch; font-size: clamp(2.05rem, 4.5vw, 3rem); line-height: 1.08; letter-spacing: -.048em; }
.intro p { margin: 0; color: #cee2eb; line-height: 1.58; }
.panel { padding: 40px; }
h2 { margin: 0 0 18px; font-size: 1.35rem; letter-spacing: -.025em; }
label { display: block; margin: 0 0 8px; font-weight: 650; }
.field { margin: 0 0 20px; }
input {
  appearance: none;
  width: 100%;
  min-height: 51px;
  padding: 11px 14px;
  border: 1px solid #567085;
  border-radius: 11px;
  color: #f4fbff;
  background: #0a1724;
  font: inherit;
}
input::placeholder { color: #a0b4c5; }
input[name="code"] { font-variant-numeric: tabular-nums; letter-spacing: .19em; }
input[name="code"]::placeholder { letter-spacing: 0; }
:focus-visible { outline: 3px solid #a1f3da; outline-offset: 3px; }
button {
  width: 100%;
  min-height: 51px;
  padding: 12px 16px;
  border: 0;
  border-radius: 11px;
  color: #06251f;
  background: #a1f3da;
  font: inherit;
  font-weight: 750;
  cursor: pointer;
}
button:hover:enabled { background: #bcffeb; }
button:disabled { opacity: .75; cursor: wait; }
.help, noscript p { color: #bacddb; font-size: .93rem; line-height: 1.55; margin: 18px 0 0; }
.message { margin-top: 16px; padding: 16px; border: 1px solid #5b867f; border-radius: 11px; background: #16312e; line-height: 1.5; }
.message[data-tone="error"] { background: #332626; border-color: #a87975; }
.message strong { display: block; margin-bottom: 4px; font-size: 1.1rem; }
.message p { margin: 0; }
@media (max-width: 690px) {
  body { padding: 16px 12px; place-items: start center; }
  main { grid-template-columns: 1fr; border-radius: 20px; }
  .intro, .panel { padding: 24px; }
  h1 { margin: 21px 0 10px; max-width: none; }
}
"""
SCRIPT_HASH = base64.b64encode(hashlib.sha256(SCRIPT.encode()).digest()).decode()
STYLE_HASH = base64.b64encode(hashlib.sha256(STYLE.encode()).digest()).decode()
PAGE = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Confirm your SmartSol email</title>
<style>{style}</style>
</head>
<body>
<main>
  <header class="intro">
    <div class="brand"><span class="mark" aria-hidden="true"><i></i><i></i><i></i><i></i><i></i><i></i><i></i><i></i></span>SmartSol</div>
    <h1>Confirm your SmartSol email</h1>
    <p>After confirmation, open the SmartSol app and sign in with the email and password you used to create your account.</p>
  </header>
  <section class="panel" aria-label="Email verification">
    <form id="confirmation" data-verify="{verify}" data-key="{key}">
      <h2>Enter your confirmation code</h2>
      <div class="field">
        <label for="email">Email address</label>
        <input id="email" name="email" type="email" autocomplete="email" autocapitalize="off" placeholder="you@example.com" maxlength="320" required>
      </div>
      <div class="field">
        <label for="code">Email code</label>
        <input id="code" name="code" type="text" inputmode="numeric" autocomplete="one-time-code" spellcheck="false" placeholder="Code from your email" maxlength="10" required>
      </div>
      <button type="submit" id="submit">Confirm email</button>
      <p class="help">Use your newest confirmation email. If it contains a link instead of a code, open that link and then return to the app.</p>
    </form>
    <div id="message" class="message" role="status" aria-live="polite" tabindex="-1" hidden>
      <strong id="message-title"></strong>
      <p id="message-detail"></p>
    </div>
    <noscript><p>Enable JavaScript to submit your confirmation code.</p></noscript>
  </section>
</main>
<script>{script}</script>
</body>
</html>"""



@router.get("/auth/confirm", include_in_schema=False)
async def confirm_signup(request: Request):
    env = request.scope.get("env")
    issuer = getattr(env, "AUTH_ISSUER", "") or ""
    key = getattr(env, "SUPABASE_PUBLISHABLE_KEY", "") or ""
    headers = {
        "Cache-Control": "no-store",
        "Referrer-Policy": "no-referrer",
        "X-Content-Type-Options": "nosniff",
    }
    if not (re.fullmatch(r"https://[a-z0-9-]+\.supabase\.co/auth/v1", issuer)
            and re.fullmatch(r"sb_publishable_[A-Za-z0-9_-]{16,128}", key)):
        return HTMLResponse(
            "<title>SmartSol email confirmation unavailable</title><p>Try again later.</p>",
            status_code=503,
            headers=headers,
        )
    origin = issuer.removesuffix("/auth/v1")
    headers["Content-Security-Policy"] = (
        "default-src 'none'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'; "
        f"script-src 'sha256-{SCRIPT_HASH}'; style-src 'sha256-{STYLE_HASH}'; connect-src {origin}"
    )
    return HTMLResponse(
        PAGE.format(verify=escape(issuer + "/verify"), key=escape(key), script=SCRIPT, style=STYLE),
        headers=headers,
    )
