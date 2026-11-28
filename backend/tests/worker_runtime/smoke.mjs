import assert from "node:assert/strict";
import { execFileSync, spawn } from "node:child_process";
import { generateKeyPairSync, randomUUID, sign } from "node:crypto";
import { once } from "node:events";
import { writeFileSync } from "node:fs";
import { request } from "node:http";
import { test } from "node:test";
import { setTimeout as delay } from "node:timers/promises";

const origin = "http://127.0.0.1:8787";
const analysisPath = "/api/v1/analyze-session";
const explanationPath = "/api/v1/ai/explain-session";
const bodyLimit = 16 * 1024;
const issuer = "https://smoke.invalid/auth/v1";
const kid = "runtime-smoke";
const { privateKey, publicKey } = generateKeyPairSync("ec", { namedCurve: "P-256" });
const encode = (value) => Buffer.from(JSON.stringify(value)).toString("base64url");
const now = Math.floor(Date.now() / 1000);
const tokenInput = [
  encode({ alg: "ES256", kid }),
  encode({
    iss: issuer, aud: "authenticated", role: "authenticated", sub: randomUUID(),
    is_anonymous: false, iat: now, exp: now + 600,
  }),
].join(".");
const token = tokenInput + "." + sign("sha256", Buffer.from(tokenInput), {
  key: privateKey, dsaEncoding: "ieee-p1363",
}).toString("base64url");
const headers = {
  Authorization: "Bearer " + token,
  "Content-Type": "application/json",
};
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
  "import json, tomllib; c=tomllib.load(open('wrangler.toml','rb')); print(json.dumps({k:c[k] for k in ('main','compatibility_date','compatibility_flags','ratelimits','durable_objects','migrations')} | {'model':c['vars']['GEMINI_MODEL']}))",
], { encoding: "utf8" }));
const { model, ratelimits, ...runtimeConfig } = production;
const config = {
  ...runtimeConfig,
  name: "smartsol-runtime-smoke",
  workers_dev: false,
  preview_urls: false,
  vars: {
    GEMINI_MODEL: model,
    AUTH_ISSUER: issuer,
    AUTH_PUBLIC_JWKS: JSON.stringify({
      keys: [{ ...publicKey.export({ format: "jwk" }), kid, alg: "ES256", use: "sig" }],
    }),
  },
};
writeFileSync("runtime-smoke.json", JSON.stringify({ ...config, ratelimits }));
writeFileSync("runtime-missing.json", JSON.stringify(config));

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
