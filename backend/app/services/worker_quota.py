"""Atomic sliding-window reservations for the Worker Gemini credential."""

import asyncio
import hashlib
import time

from .gemini_errors import GeminiRateLimitError, GeminiUnavailableError

SCHEMA = """CREATE TABLE IF NOT EXISTS reservations (
    subject TEXT NOT NULL, reserved_at REAL NOT NULL
)"""

# A single SQLite statement checks both limits and reserves one attempt.
# The caller supplies only an authenticated, pseudonymized subject.
RESERVE = """
INSERT INTO reservations(subject, reserved_at)
SELECT ?, ?
WHERE (SELECT COUNT(*) FROM reservations WHERE reserved_at > ?) < ?
AND (SELECT COUNT(*) FROM reservations WHERE reserved_at > ? AND subject = ?) < ?
RETURNING 1 AS allowed
"""


async def reserve_quota(env, subject):
    try:
        from workers import Request

        if subject is None:
            raise ValueError("Missing authenticated subject")

        principal = hashlib.sha256(
            f"{env.AUTH_ISSUER}:{subject}".encode("utf-8")
        ).hexdigest()
        request = Request("https://quota.internal/reserve", method="POST", body=principal)
        async with asyncio.timeout(3):
            result = await env.GEMINI_QUOTA.getByName("gemini-provider").fetch(request)
        status = int(result.status)
    except Exception:
        raise GeminiUnavailableError("Gemini quota service is unavailable.") from None
    if status == 429:
        raise GeminiRateLimitError("SmartSol's Gemini request limit has been reached. Try again later.")
    if status != 204:
        raise GeminiUnavailableError("Gemini quota service is unavailable.")


def reserve_in_storage(execute, subject, global_limit, user_limit, now=None):
    now = time.time() if now is None else now
    cutoff = now - 60
    execute("DELETE FROM reservations WHERE reserved_at <= ?", cutoff)
    return bool(list(execute(RESERVE, subject, now, cutoff, global_limit,
                             cutoff, subject, user_limit)))
