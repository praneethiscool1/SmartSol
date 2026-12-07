"""Verify real Supabase authentication against the local SmartSol Worker."""

import argparse
import base64
import getpass
import json
from pathlib import Path
import tomllib
import urllib.error
import urllib.request
from uuid import UUID


ROOT = Path(__file__).resolve().parents[1]
SETTINGS = ROOT / ".wrangler" / "delivery-client.json"
LOOPBACK = "http://127.0.0.1:18786"


class NoRedirects(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, request, fp, code, msg, headers, new_url):
        return None


def json_post(url, data, headers):
    request = urllib.request.Request(
        url,
        method="POST",
        data=json.dumps(data).encode(),
        headers={"Content-Type": "application/json", **headers},
    )
    with urllib.request.build_opener(NoRedirects()).open(request, timeout=20) as response:
        return json.load(response)


def claims(token):
    part = token.split(".")[1]
    return json.loads(base64.urlsafe_b64decode(part + "=" * (-len(part) % 4)))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.parse_args()
    with (ROOT / "wrangler.toml").open("rb") as config:
        issuer = tomllib.load(config)["vars"]["AUTH_ISSUER"]
    project = issuer.removesuffix("/auth/v1")
    current = json.loads(SETTINGS.read_text()) if SETTINGS.exists() else {}
    publishable = current.get("publishable_key") if current.get("project_url") == project else None
    publishable = publishable or getpass.getpass("Supabase publishable key (input hidden): ").strip()
    if not publishable.startswith("sb_publishable_"):
        raise SystemExit("Use the publishable client key from Supabase Connect.")
    email = input("Confirmed staging test account email: ").strip()
    password = getpass.getpass("Staging test account password (input hidden): ")
    try:
        response = json_post(
            issuer + "/token?grant_type=password",
            {"email": email, "password": password},
            {"apikey": publishable},
        )
    except urllib.error.HTTPError as error:
        raise SystemExit(f"Supabase sign-in returned HTTP {error.code}. Verify the account and key.")
    finally:
        del password
    token = response["access_token"]
    identity = claims(token)
    subject = str(UUID(identity["sub"]))
    if response["user"]["id"] != subject or identity["iss"] != issuer:
        raise SystemExit("Token subject or issuer did not match the staging account.")
    with (ROOT / "backend" / "examples" / "simulated_session_summary.json").open() as sample:
        payload = json.load(sample)
    try:
        report = json_post(
            LOOPBACK + "/api/v1/analyze-session",
            payload,
            {"Authorization": "Bearer " + token},
        )
    except urllib.error.HTTPError as error:
        raise SystemExit(f"The local Worker rejected the test request with HTTP {error.code}.")
    if report.get("assessment_status") != "demonstration_only":
        raise SystemExit("The local Worker did not return the expected simulated analysis.")
    previous = current.get("tester_subjects", []) if current.get("project_url") == project else []
    SETTINGS.parent.mkdir(exist_ok=True)
    SETTINGS.write_text(json.dumps({
        "project_url": project,
        "publishable_key": publishable,
        "tester_subjects": sorted({*previous, subject}),
    }), encoding="utf-8")
    print("Verified: Supabase issued a real token and the local Worker returned simulated analysis.")
    print("Stored only public client configuration and approved tester IDs in ignored .wrangler data.")


if __name__ == "__main__":
    main()
