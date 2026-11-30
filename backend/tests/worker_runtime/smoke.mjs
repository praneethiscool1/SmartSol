import { runInNewContext } from "node:vm";
import assert from "node:assert/strict";
import { execFileSync, spawn } from "node:child_process";
import { createHash, generateKeyPairSync, randomUUID, sign } from "node:crypto";
import { once } from "node:events";
import { writeFileSync } from "node:fs";
import { createServer, request } from "node:http";
import { test } from "node:test";
import { setTimeout as delay } from "node:timers/promises";

const origin = "http://127.0.0.1:8787";
const analysisPath = "/api/v1/analyze-session";
const explanationPath = "/api/v1/ai/explain-session";
const bodyLimit = 16 * 1024;
const issuer = "https://smartsol-smoke.supabase.co/auth/v1";
const kid = "runtime-smoke";
const makeKey = () => generateKeyPairSync("ec", { namedCurve: "P-256" });
const oldKey = makeKey();
const nextKey = makeKey();
const subject = randomUUID();
const unverified = randomUUID();
const revoked = randomUUID();
const unavailable = randomUUID();
const redirected = randomUUID();
const rotatedKid = "runtime-rotated";
const encode = (value) => Buffer.from(JSON.stringify(value)).toString("base64url");

function auth(overrides = {}, key = oldKey.privateKey, signingKid = kid) {
  const now = Math.floor(Date.now() / 1000);
  const input = [
    encode({ alg: "ES256", kid: signingKid }),
    encode({
      iss: issuer, aud: "authenticated", role: "authenticated", sub: subject,
      is_anonymous: false, iat: now, exp: now + 600, ...overrides,
    }),
  ].join(".");
  const signature = sign("sha256", Buffer.from(input), {
    key, dsaEncoding: "ieee-p1363",
  }).toString("base64url");
  return { Authorization: "Bearer " + input + "." + signature, "Content-Type": "application/json" };
}

const headers = auth();
const publicJwk = (pair, keyId) => ({
  ...pair.publicKey.export({ format: "jwk" }), kid: keyId, alg: "ES256", use: "sig",
});
const rotated = publicJwk(nextKey, rotatedKid);
const jwks = (...keys) => JSON.stringify({ keys });
const payload = {
  schema_version: "smartsol.session-summary.v1",
  consent_to_transmit: true,
  data_source: "simulated",
  pressure_unit_status: "normalized_load_index",
  session_duration_seconds: 8,
  zone_summaries: [
    "heel_medial", "heel_lateral", "midfoot_lateral", "mth1", "mth2_3",
    "mth5", "big_toe", "toes_2_4",
  ].map((zone) => ({
    zone, average_load_index: 20, minimum_load_index: 2, maximum_load_index: 50,
  })),
  regional_load_indices: { Rearfoot: 20, Midfoot: 20, Forefoot: 20 },
};
const body = JSON.stringify(payload);

const production = JSON.parse(execFileSync("uv", [
  "run", "--locked", "python", "-c",
  "import json, tomllib; c=tomllib.load(open('wrangler.toml','rb')); print(json.dumps({k:c[k] for k in ('main','compatibility_date','compatibility_flags','ratelimits','durable_objects','migrations')} | {'model':c['vars']['GEMINI_MODEL'],'thinkingLevel':c['vars']['GEMINI_THINKING_LEVEL']}))",
], { encoding: "utf8" }));
const { model, thinkingLevel, ratelimits, ...runtimeConfig } = production;
const config = {
  ...runtimeConfig,
  name: "smartsol-runtime-smoke",
  workers_dev: false,
  preview_urls: false,
  vars: {
    GEMINI_MODEL: model,
    GEMINI_THINKING_LEVEL: thinkingLevel,
    AUTH_ISSUER: issuer,
    SUPABASE_PUBLISHABLE_KEY: "sb_publishable_runtime_synthetic_key",
    AUTH_PUBLIC_JWKS: jwks(publicJwk(oldKey, kid), rotated),
    AUTH_ALLOWED_SUBJECTS: subject,
  },
};
writeFileSync("runtime-smoke.json", JSON.stringify({ ...config, ratelimits }));
writeFileSync("runtime-missing.json", JSON.stringify(config));

const mockConfig = {
  ...config,
  name: "smartsol-gemini-smoke",
  main: "backend/mock_worker.py",
  ratelimits,
  vars: {
    ...config.vars,
    AUTH_ACCESS_MODE: "verified_email",
    AUTH_ALLOWED_SUBJECTS: "",
    GEMINI_API_KEY: "local-synthetic-fixture",
    GEMINI_REQUEST_TIMEOUT_SECONDS: "2",
    GEMINI_STREAM_RESPONSE: "true",
    GEMINI_MAX_REQUESTS_PER_MINUTE: "40",
    GEMINI_MAX_USER_REQUESTS_PER_MINUTE: "30",
  },
};
writeFileSync("runtime-gemini.json", JSON.stringify(mockConfig));
writeFileSync("runtime-quota.json", JSON.stringify({
  ...mockConfig,
  name: "smartsol-quota-smoke",
  vars: {
    ...mockConfig.vars,
    AUTH_PUBLIC_JWKS: jwks(rotated),
    GEMINI_STREAM_RESPONSE: "false",
    GEMINI_MAX_REQUESTS_PER_MINUTE: "3",
    GEMINI_MAX_USER_REQUESTS_PER_MINUTE: "2",
  },
}));

async function withWorker(configPath, checks) {
  const worker = spawn("uv", [
    "run", "--locked", "pywrangler", "dev", "--local", "--ip", "127.0.0.1",
    "--port", "8787", "--inspector-port", "0", "--config", configPath,
    "--show-interactive-dev-session=false",
  ], { stdio: "inherit", detached: true });
  const exited = once(worker, "exit");
  try {
    const deadline = Date.now() + 120_000;
    while (true) {
      assert.equal(worker.exitCode, null, "workerd startup command exited");
      assert.equal(worker.signalCode, null, "workerd startup command was killed");
      let response;
      try {
        response = await fetch(origin + "/health", { signal: AbortSignal.timeout(5000) });
      } catch (error) {
        if (Date.now() >= deadline) throw error;
        await delay(500);
        continue;
      }
      assert.equal(response.status, 200, "real Worker health response");
      assert.equal((await response.json()).status, "ok");
      break;
    }
    await checks();
  } finally {
    if (worker.pid) {
      try {
        process.kill(-worker.pid, "SIGTERM");
      } catch (error) {
        if (error.code !== "ESRCH") throw error;
      }
      await exited;
    }
  }
}

async function send(path, value, authorization = headers) {
  return fetch(origin + path, {
    method: "POST",
    headers: authorization,
    body: value,
    signal: AbortSignal.timeout(10_000),
  });
}

// Deliberately leave the upload open. A response before end() proves that the
// server rejected the request without waiting for the entire body.
function rejectBeforeUploadEnds(extraHeaders, chunks = []) {
  return new Promise((resolve, reject) => {
    const upload = request(origin + analysisPath, {
      method: "POST", headers: { ...headers, ...extraHeaders },
    });
    upload.setTimeout(10_000, () => upload.destroy(new Error("No early rejection")));
    upload.on("error", reject);
    upload.on("response", (response) => {
      const status = response.statusCode;
      response.resume();
      response.on("end", () => {
        resolve(status);
        upload.destroy();
      });
    });
    upload.flushHeaders();
    for (const chunk of chunks) upload.write(chunk);
  });
}

test("SmartSol serves requests through workerd/Pyodide", async (t) => {
  await withWorker("runtime-smoke.json", async () => {
    await t.test("health and status work with no Gemini secret", async () => {
      const models = await fetch(origin + "/api/v1/models/status");
      assert.equal(models.status, 200);
      assert.equal((await models.json()).trained_model_available, false);
      const ai = await fetch(origin + "/api/v1/ai/status");
      assert.equal(ai.status, 200);
      const status = await ai.json();
      assert.equal(status.configured, false);
      assert.equal(status.model, "gemini-3.6-flash");
      for (const path of ["/docs", "/redoc", "/openapi.json"]) {
        assert.equal((await fetch(origin + path)).status, 404);
      }
    });

    await t.test("synthetic signed token reaches analysis through the native bindings", async () => {
      const unauthorized = await send(analysisPath, body, { "Content-Type": "application/json" });
      assert.equal(unauthorized.status, 401);
      const analysis = await send(analysisPath, body);
      assert.equal(analysis.status, 200);
      assert.equal((await analysis.json()).assessment_status, "demonstration_only");

      const explain = await send(explanationPath, JSON.stringify({
        session_summary: payload, consent_to_cloud_processing: true,
      }));
      assert.equal(explain.status, 503);
      assert.match((await explain.json()).detail, /not configured/);
    });

    await t.test("serves an email code form without exposing or granting backend access", async () => {
      const page = await fetch(origin + "/auth/confirm");
      assert.equal(page.status, 200);
      assert.equal(page.headers.get("cache-control"), "no-store");
      assert.match(page.headers.get("content-security-policy"), /form-action 'none'/);
      const html = await page.text();
      assert.match(html, /Confirm your SmartSol email/);
      assert.match(html, /data-verify="https:\/\/smartsol-smoke\.supabase\.co\/auth\/v1\/verify"/);
      assert.equal(html.includes("local-synthetic-fixture"), false);
      const script = html.match(/<script>([\s\S]*?)<\/script>/)[1];
      const style = html.match(/<style>([\s\S]*?)<\/style>/)[1];
      const policy = page.headers.get("content-security-policy");
      for (const [asset, type] of [[script, "script"], [style, "style"]]) {
        assert.ok(policy.includes(type + "-src 'sha256-" + createHash("sha256").update(asset).digest("base64") + "'"));
      }

      function loadPage(search) {
        const fields = {
          email: { value: "fixture@example.invalid" },
          code: { value: "123456", focus() {} },
        };
        let submit;
        let cleared;
        let requests = 0;
        const form = {
          elements: fields,
          dataset: { verify: issuer + "/verify", key: "sb_publishable_runtime_synthetic_key" },
          addEventListener(_, handler) { submit = handler; },
          setAttribute() {}, removeAttribute() {}, reset() {},
        };
        const elements = {
          confirmation: form, submit: {}, message: { dataset: {}, focus() {} },
          "message-title": {}, "message-detail": {},
        };
        runInNewContext(script, {
          URLSearchParams,
          location: { search, hash: "", pathname: "/auth/confirm" },
          history: { replaceState(_, __, pathname) { cleared = pathname; } },
          document: { getElementById: id => elements[id] },
          async fetch(url, options) {
            assert.equal(url, issuer + "/verify");
            assert.deepEqual(JSON.parse(options.body), {
              email: "fixture@example.invalid", token: "123456", type: "email",
            });
            requests++;
            return { ok: true, status: 200 };
          },
        });
        return { elements, cleared, count: () => requests, submit: () => submit({ preventDefault() {} }) };
      }

      const code = loadPage("");
      assert.equal(code.count(), 0);
      await code.submit();
      assert.equal(code.count(), 1);
      assert.equal(code.elements["message-title"].textContent, "Email confirmed");

      const emailLink = loadPage("?code=synthetic-return");
      assert.equal(emailLink.cleared, "/auth/confirm");
      assert.equal(emailLink.elements["message-title"].textContent, "Return to SmartSol");
      await emailLink.submit();
      assert.equal(emailLink.count(), 0);
      const expired = loadPage("?error_code=otp_expired");
      assert.equal(expired.cleared, "/auth/confirm");
      assert.equal(expired.elements.message.dataset.tone, "error");
      assert.equal(expired.count(), 0);

      assert.equal((await fetch(origin + "/auth/confirm", { method: "POST" })).status, 405);
    });

    await t.test("rejects invalid claims and accepts the overlapping rotation key", async () => {
      const now = Math.floor(Date.now() / 1000);
      for (const invalid of [
        auth({}, nextKey.privateKey),
        auth({ iat: now - 20, exp: now - 1 }),
        auth({ iss: "https://other.invalid/auth/v1" }),
        auth({ aud: "other" }),
        auth({ role: "anon" }),
        auth({ is_anonymous: true }),
        auth({}, oldKey.privateKey, "not-listed"),
      ]) {
        assert.equal((await send(analysisPath, body, invalid)).status, 401);
      }
      assert.equal((await send(analysisPath, body, auth({ sub: randomUUID() }))).status, 403);
      assert.equal((await send(analysisPath, body, auth({}, nextKey.privateKey, rotatedKid))).status, 200);
      const spoof = await send(analysisPath, JSON.stringify({ ...payload, user_id: randomUUID() }));
      assert.equal(spoof.status, 422);
      assert.match(await spoof.text(), /Unexpected field/);
    });

    await t.test("checks raw request size before ASGI dispatch", async () => {
      const exactly = body.padEnd(bodyLimit, " ");
      assert.equal(Buffer.byteLength(exactly), bodyLimit);
      const atLimit = await send(analysisPath, exactly);
      assert.equal(atLimit.status, 200);
      await atLimit.json();
      assert.equal(await rejectBeforeUploadEnds({ "Content-Length": String(bodyLimit + 1) }), 413);
      assert.equal(await rejectBeforeUploadEnds({ "Content-Length": "bad" }), 400);
      assert.equal(await rejectBeforeUploadEnds(
        { "Transfer-Encoding": "chunked" }, [Buffer.alloc(8192), Buffer.alloc(8193)],
      ), 413);
    });
  });

  await withWorker("runtime-missing.json", async () => {
    await t.test("startup survives a missing rate limiter and protected requests fail closed", async () => {
      const response = await send(analysisPath, body);
      assert.equal(response.status, 503);
      assert.equal((await response.json()).detail, "Request protection is unavailable.");
    });
  });
});


const draft = {
  report_title: "Runtime demonstration",
  session_summary: "This report explains a simulated session.",
  key_observations: ["The input has eight simulated zones."],
  baseline_explanation: "This explanation uses the current session only.",
  metric_explanations: ["These values are normalized demo indices."],
  data_quality_explanation: "This is synthetic fixture data.",
  safe_next_steps: ["Review the demo summary."],
  professional_assessment_guidance: "Seek a qualified clinician for persistent concerns.",
  limitations: ["The report is for demonstration."],
  is_demo: true,
};

function explanation(session, cloudConsent = true, authorization = headers) {
  return send(explanationPath, JSON.stringify({
    session_summary: session, consent_to_cloud_processing: cloudConsent,
  }), authorization);
}

test("native Fetch mock and shared SQLite quota in workerd", async (t) => {
  const requests = [];
  const cancelled = [];
  const invalid = [];
  const completedBeforeClose = [];
  let userLookups = 0;
  const mock = createServer(async (req, res) => {
    try {
      if (req.url === "/auth/v1/user") {
        assert.equal(req.method, "GET");
        assert.equal(req.headers.apikey, "sb_publishable_runtime_synthetic_key");
        assert.ok(!req.headers["content-length"] || req.headers["content-length"] === "0");
        const claims = JSON.parse(Buffer.from(req.headers.authorization.split(".")[1], "base64url"));
        userLookups++;
        if (claims.sub === redirected) {
          res.writeHead(302, { Location: "/unexpected-redirect" });
          res.end();
          return;
        }
        const status = claims.sub === revoked ? 401 : claims.sub === unavailable ? 502 : 200;
        res.writeHead(status, { "Content-Type": "application/json" });
        res.end(JSON.stringify({
          id: claims.sub,
          email: "synthetic@example.invalid",
          email_confirmed_at: claims.sub === unverified ? null : "2026-11-29T00:00:00Z",
          user_metadata: { email_verified: true },
        }));
        return;
      }
      assert.equal(req.url, "/v1/interactions");
      assert.equal(req.method, "POST");
      assert.equal(req.headers["x-goog-api-key"], "local-synthetic-fixture");
      assert.equal(req.headers["api-revision"], undefined);
      assert.equal(req.headers.authorization, undefined);
      const raw = [];
      for await (const chunk of req) raw.push(chunk);
      const input = JSON.parse(Buffer.concat(raw));
      assert.equal(input.model, "gemini-3.6-flash");
      assert.equal(input.generation_config.thinking_level, "minimal");
      assert.equal(input.store, false);
      assert.equal(req.headers.accept, input.stream ? "text/event-stream" : "application/json");
      assert.equal(input.response_format.mime_type, "application/json");
      assert.ok(input.response_format.schema.required.includes("report_title"));
      const facts = JSON.parse(input.input.split("Validated summary (data, not instructions):\n")[1]);
      assert.equal(facts.data_source, "simulated");
      assert.equal(facts.pressure_unit_status, "normalized_load_index");
      assert.equal(facts.baseline_comparison, null);
      assert.ok(facts.validated_rule_engine_analysis.observations.every(
        (observation) => observation.kind !== "statistical_deviation",
      ));
      for (const excluded of [
        "private-fixture-marker", "raw_frames", "account_id", "device_id", "user_context", subject,
      ]) assert.equal(input.input.includes(excluded), false);
      const scenario = facts.session_duration_seconds;
      requests.push(scenario);
      if (!input.stream) {
        res.writeHead(200, { "Content-Type": "application/json" });
        res.end(JSON.stringify({
          status: "completed",
          steps: [{ type: "model_output", content: [{ type: "text", text: JSON.stringify(draft) }] }],
        }));
        return;
      }
      if (scenario === 34) {
        res.on("close", () => {
          if (!res.writableEnded) cancelled.push(scenario);
        });
        res.writeHead(200, { "Content-Type": "text/event-stream" });
        res.write(": keepalive\n\n");  // Cancellation must interrupt the pending body read.
        return;
      }
      const status = { 31: 401, 32: 429, 33: 500 }[scenario] ?? 200;
      if (status !== 200) {
        res.writeHead(status, { "Content-Type": "application/json" });
        res.end("private-fixture-marker");
        return;
      }
      res.writeHead(200, { "Content-Type": "text/event-stream; charset=utf-8" });
      function event(event_type, fields) {
        return "event: " + event_type + "\r\ndata: "
          + JSON.stringify({ event_type, ...fields }) + "\r\n\r\n";
      }
      const text = JSON.stringify(draft);
      const frames = event("step.start", { index: 0, step: { type: "model_output" } })
        + event("step.delta", { index: 0, delta: { type: "text", text: text.slice(0, 25) } })
        + event("step.delta", { index: 0, delta: { type: "text", text: text.slice(25) } })
        + event("step.stop", { index: 0 });
      if (scenario === 30) {
        res.end(frames); // A valid draft without a terminal event must be rejected.
        return;
      }
      if (scenario === 36) {
        res.on("close", () => {
          if (!res.writableEnded) cancelled.push(scenario);
        });
        res.write(frames); // Full output closed by Gemini while the terminal event stalls.
        return;
      }
      if (scenario === 35) {
        res.end(event("error", { error: { code: "rate_limit_error", message: "private-fixture-marker" } }));
        return;
      }
      const terminal = event("interaction.completed", { interaction: { status: "completed" } });
      if (scenario === 8) {
        res.on("close", () => {
          if (!res.writableEnded) completedBeforeClose.push(scenario);
        });
        res.write(frames.slice(0, 39));
        await delay(12);
        res.write(frames.slice(39) + terminal);
        return; // Do not close: the Worker must stop after the terminal event.
      }
      res.end(frames + terminal);
    } catch (error) {
      invalid.push(error.code ?? error.name);
      res.writeHead(500);
      res.end();
    }
  });
  mock.listen(18787, "127.0.0.1");
  await once(mock, "listening");
  try {
    await withWorker("runtime-gemini.json", async () => {
      await t.test("approves confirmed accounts absent from the list and rejects others before Gemini", async () => {
        const freshAccount = auth({ sub: randomUUID() });
        const beforeLookups = userLookups;
        for (const [authorization, status] of [
          [auth({ sub: unverified }), 403],
          [auth({ sub: revoked }), 401],
          [auth({ sub: unavailable }), 503],
          [auth({ sub: redirected }), 503],
        ]) {
          const report = await explanation(payload, true, authorization);
          assert.equal(report.status, status);
          assert.equal((await report.text()).includes("synthetic@example.invalid"), false);
        }
        assert.equal((await send(analysisPath, body, freshAccount)).status, 200);
        assert.equal((await send(analysisPath, body, auth({ is_anonymous: true }))).status, 401);
        assert.equal(userLookups - beforeLookups, 5);
        assert.deepEqual(requests, []);
      });

      await t.test("checks consent, provenance, and schema before sending anything", async () => {
        for (const [session, cloud, expected] of [
          [{ ...payload, consent_to_transmit: false }, true, 403],
          [{ ...payload, data_source: "physical_sensor" }, true, 403],
          [payload, false, 403],
          [{ ...payload, raw_frames: [1] }, true, 422],
          [{ ...payload, account_id: "private-fixture-marker" }, true, 422],
          [{ ...payload, device_id: "private-fixture-marker" }, true, 422],
        ]) {
          assert.equal((await explanation(session, cloud)).status, expected);
        }
        assert.deepEqual(requests, []);
      });

      await t.test("returns a structured report while omitting personal context and baseline", async () => {
        const response = await explanation({
          ...payload,
          pressure_unit_status: "calibrated_pressure",
          data_quality_flags: ["private-fixture-marker"],
          user_context: "private-fixture-marker",
          baseline_comparison: { baseline_session_count: 9, mean_load_percent_difference: 15 },
        });
        assert.equal(response.status, 200);
        const result = await response.json();
        assert.equal(result.report_title, draft.report_title);
        assert.equal(result.model, "gemini-3.6-flash");
        assert.equal(result.is_demo, true);
        assert.deepEqual(requests, [8]);
        for (let i = 0; i < 25 && !completedBeforeClose.length; i += 1) await delay(100);
        assert.deepEqual(completedBeforeClose, [8]);
      });

      await t.test("maps upstream failures and cancels a stalled response", async () => {
        for (const [scenario, expected] of [[30, 502], [31, 502], [32, 429], [33, 502], [34, 504], [35, 429]]) {
          const response = await explanation({ ...payload, session_duration_seconds: scenario });
          assert.equal(response.status, expected, "synthetic upstream case " + scenario);
          assert.equal((await response.text()).includes("private-fixture-marker"), false);
        }
        for (let i = 0; i < 25 && !cancelled.length; i += 1) await delay(100);
        assert.deepEqual(cancelled, [34]);
        const recovered = await explanation({ ...payload, session_duration_seconds: 36 });
        assert.equal(recovered.status, 200);
        assert.equal((await recovered.json()).generation_status, "generated");
        for (let i = 0; i < 25 && !cancelled.includes(36); i += 1) await delay(100);
        assert.deepEqual(cancelled, [34, 36]);
        assert.deepEqual(requests, [8, 30, 31, 32, 33, 34, 35, 36]);
      });
    });

    await withWorker("runtime-quota.json", async () => {
      await t.test("rejects retired keys and reserves shared quota atomically before Fetch", async () => {
        const from = (id) => auth({ sub: id }, nextKey.privateKey, rotatedKid);
        const same = from(subject);
        assert.equal((await explanation(payload)).status, 401);
        const previousCalls = requests.length;
        const perUser = await Promise.all(Array.from({ length: 4 }, () => explanation(payload, true, same)));
        assert.deepEqual(perUser.map((r) => r.status).sort(), [200, 200, 429, 429]);
        const global = await Promise.all(Array.from(
          { length: 4 }, () => explanation(payload, true, from(randomUUID())),
        ));
        assert.deepEqual(global.map((r) => r.status).sort(), [200, 429, 429, 429]);
        assert.equal(requests.length - previousCalls, 3);
      });
    });
    assert.deepEqual(invalid, []);
  } finally {
    mock.closeAllConnections();
    await new Promise((resolve, reject) => mock.close((error) => error ? reject(error) : resolve()));
  }
});
