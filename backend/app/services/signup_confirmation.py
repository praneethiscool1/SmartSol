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
form.addEventListener('submit', async (event) => {
  event.preventDefault();
  const email = form.elements.email.value.trim();
  const token = form.elements.code.value.trim();
  if (!email || !/^[0-9]{6,10}$/.test(token)) {
    message.textContent = 'Enter your email address and the code from your newest SmartSol email.';
    return;
  }
  button.disabled = true;
  message.textContent = 'Checking your code…';
  try {
    const response = await fetch(form.dataset.verify, {
      method: 'POST',
      headers: {'Content-Type': 'application/json', 'apikey': form.dataset.key},
      body: JSON.stringify({email, token, type: 'email'}),
      credentials: 'omit',
      redirect: 'error',
      cache: 'no-store',
    });
    if (response.ok) {
      form.reset();
      form.hidden = true;
      message.textContent = 'Email confirmed. Open SmartSol and sign in with your email and password.';
    } else if (response.status === 429) {
      message.textContent = 'Too many attempts. Wait a few minutes and try again.';
    } else {
      message.textContent = 'Your email could not be confirmed. Check the address and use the code from the newest email.';
    }
  } catch (_) {
    message.textContent = 'Could not reach SmartSol sign-in. Check your connection and try again.';
  } finally {
    button.disabled = false;
  }
});
"""
SCRIPT_HASH = base64.b64encode(hashlib.sha256(SCRIPT.encode()).digest()).decode()
PAGE = """<!doctype html>
<html lang="en">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Confirm your SmartSol email</title>
<main>
<h1>Confirm your SmartSol email</h1>
<p>Enter the email address you used to sign up and the code from your newest SmartSol email.</p>
<form id="confirmation" data-verify="{verify}" data-key="{key}">
<p><label>Email address <input name="email" type="email" autocomplete="email" maxlength="320" required></label></p>
<p><label>Confirmation code <input name="code" type="text" inputmode="numeric" autocomplete="one-time-code" maxlength="10" required></label></p>
<button type="submit" id="submit">Confirm email</button>
</form>
<p id="message" role="status" aria-live="polite"></p>
<noscript><p>Enable JavaScript to submit the confirmation code.</p></noscript>
</main><script>{script}</script>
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
        f"script-src 'sha256-{SCRIPT_HASH}'; connect-src {origin}"
    )
    return HTMLResponse(
        PAGE.format(verify=escape(issuer + "/verify"), key=escape(key), script=SCRIPT),
        headers=headers,
    )
