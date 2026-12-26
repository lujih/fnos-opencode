// Integration tests for the fnOS gateway adapter.
// Run: node --test tests/gateway/
import test, { before, after } from "node:test"
import assert from "node:assert/strict"
import http from "node:http"
import net from "node:net"
import fs from "node:fs"
import os from "node:os"
import path from "node:path"
import { spawn } from "node:child_process"

const ROOT = path.resolve(import.meta.dirname, "..", "..")
const GATEWAY = path.join(ROOT, "packages", "opencode-gateway", "gateway-proxy.mjs")
const NODE = process.execPath
const PREFIX = "/app/opencode-fnos"

let tmp, gwPort, upPort, gateway, upstream
const seen = []

function freePort() {
  return new Promise((resolve, reject) => {
    const s = net.createServer()
    s.once("error", reject)
    s.listen(0, "127.0.0.1", () => {
      const { port } = s.address()
      s.close(() => resolve(port))
    })
  })
}

function sleep(ms) {
  return new Promise((r) => setTimeout(r, ms))
}

async function waitFor(fn, label, timeoutMs = 15000) {
  const started = Date.now()
  let last
  while (Date.now() - started < timeoutMs) {
    try {
      if (await fn()) return
    } catch (err) {
      last = err
    }
    await sleep(100)
  }
  throw new Error(`timeout waiting for ${label}${last ? `: ${last.message}` : ""}`)
}

function request(urlPath, { method = "GET", headers = {}, body = null } = {}) {
  return new Promise((resolve, reject) => {
    const req = http.request({ host: "127.0.0.1", port: gwPort, path: urlPath, method, headers }, (res) => {
      const chunks = []
      res.on("data", (c) => chunks.push(c))
      res.on("end", () => resolve({ status: res.statusCode, headers: res.headers, body: Buffer.concat(chunks).toString("utf8") }))
    })
    req.on("error", reject)
    if (body != null) req.write(body)
    req.end()
  })
}

function rawRequest(text, settleMs = 1500) {
  return new Promise((resolve, reject) => {
    const socket = net.connect(gwPort, "127.0.0.1", () => socket.write(text))
    let buf = ""
    socket.setEncoding("utf8")
    socket.on("data", (d) => { buf += d })
    socket.on("error", reject)
    const timer = setTimeout(() => { socket.destroy(); resolve(buf) }, settleMs)
    socket.on("close", () => { clearTimeout(timer); resolve(buf) })
  })
}

const admin = { "x-trim-isadmin": "true", "x-trim-userid": "1000", "x-trim-username": "admin" }
const appReferer = () => `http://127.0.0.1:${gwPort}${PREFIX}/`

before(async () => {
  tmp = fs.mkdtempSync(path.join(os.tmpdir(), "fnos-gateway-test-"))
  fs.mkdirSync(path.join(tmp, "var"), { recursive: true })
  fs.mkdirSync(path.join(tmp, "tmp"), { recursive: true })
  fs.writeFileSync(path.join(tmp, "password"), "test-password")
  fs.writeFileSync(path.join(tmp, "fake-opencode"), `#!/bin/sh\nenv > "${path.join(tmp, "child-env.txt")}"\necho "upstream secret probe: sk-abcdefghijklmnopqrstuvwxyz Bearer abcdefghijklmnop" >&2\nexec sleep 600\n`, { mode: 0o755 })

  upPort = await freePort()
  upstream = http.createServer((req, res) => {
    seen.push({ url: req.url, headers: req.headers })
    if (req.url.startsWith("/api/info")) {
      res.writeHead(200, { "content-type": "application/json" })
      res.end('{"version":"2.6.7"}')
      return
    }
    if (req.url === "/" && String(req.headers.accept || "").includes("text/html")) {
      res.writeHead(200, { "content-type": "text/html; charset=utf-8" })
      res.end("<!doctype html><html><head><title>mock</title></head><body>mock upstream</body></html>")
      return
    }
    res.writeHead(200, { "content-type": "application/json" })
    res.end(JSON.stringify({ ok: true, url: req.url, headers: req.headers }))
  })
  upstream.on("upgrade", (req, socket) => {
    seen.push({ url: req.url, headers: req.headers, upgrade: true })
    socket.write("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n\r\n")
    socket.end()
  })
  await new Promise((r) => upstream.listen(upPort, "127.0.0.1", r))

  gwPort = await freePort()
  gateway = spawn(NODE, [GATEWAY], {
    env: {
      PATH: process.env.PATH,
      HOME: tmp,
      TMPDIR: path.join(tmp, "tmp"),
      GATEWAY_DEBUG_TCP: String(gwPort),
      GATEWAY_PREFIX: PREFIX,
      OPENCODE_UPSTREAM: `127.0.0.1:${upPort}`,
      OPENCODE_PASSWORD_FILE: path.join(tmp, "password"),
      OPENCODE_BIN: path.join(tmp, "fake-opencode"),
      TRIM_PKGVAR: path.join(tmp, "var"),
      TRIM_PKGTMP: path.join(tmp, "tmp"),
      TRIM_APPDEST: path.join(tmp, "appdest"),
      GATEWAY_VERSION: "test",
      OPENCODE_UPSTREAM_VERSION: "2.6.7",
    },
    stdio: ["ignore", "pipe", "pipe"],
  })
  gateway.stdout.on("data", () => {})
  gateway.stderr.on("data", () => {})
  await waitFor(async () => {
    const r = await request(`${PREFIX}/__gateway/health`)
    return r.status === 200
  }, "gateway health")
})

after(async () => {
  try { gateway?.kill("SIGTERM") } catch {}
  await sleep(500)
  try { gateway?.kill("SIGKILL") } catch {}
  await new Promise((r) => upstream?.close(r) ?? r())
  fs.rmSync(tmp, { recursive: true, force: true })
})

test("admin-only access", async () => {
  assert.equal((await request(`${PREFIX}/`)).status, 403)
  const ok = await request(`${PREFIX}/`, { headers: { ...admin, accept: "text/html" } })
  assert.equal(ok.status, 200)
})

test("HTML response gets the settings-sync script injected", async () => {
  const r = await request(`${PREFIX}/`, { headers: { ...admin, accept: "text/html" } })
  assert.equal(r.status, 200)
  assert.match(r.body, /__gateway\/ui-settings-bootstrap\.js/)
})

test("path prefix is a segment boundary", async () => {
  const r = await request(`${PREFIX}XYZ/secret`, { headers: admin })
  assert.equal(r.status, 404)
})

test("path traversal is rejected but '..' inside a filename is allowed", async () => {
  assert.equal((await request(`${PREFIX}/../secret`, { headers: admin })).status, 404)
  assert.equal((await request(`${PREFIX}/%2e%2e/secret`, { headers: admin })).status, 404)
  const ok = await request(`${PREFIX}/my..file.txt`, { headers: admin })
  assert.equal(ok.status, 200)
  assert.equal(JSON.parse(ok.body).url, "/my..file.txt")
})

test("duplicate identity headers are rejected", async () => {
  const raw = [
    `GET ${PREFIX}/api/info HTTP/1.1`,
    `Host: 127.0.0.1:${gwPort}`,
    "X-Trim-Isadmin: true",
    "X-Trim-Userid: 1000",
    "X-Trim-Userid: 1001",
    "Connection: close",
    "", "",
  ].join("\r\n")
  const resp = await rawRequest(raw)
  assert.match(resp, /^HTTP\/1\.1 400/)
})

test("session cookie, fnOS identity headers and spoofed forwarding headers are not forwarded", async () => {
  const r = await request(`${PREFIX}/echo`, {
    headers: {
      ...admin,
      cookie: "fnos_session=secret",
      "x-forwarded-for": "203.0.113.9",
      "x-real-ip": "203.0.113.9",
      "x-forwarded-proto": "https",
      forwarded: "for=203.0.113.9",
      origin: `http://127.0.0.1:${gwPort}`,
    },
  })
  assert.equal(r.status, 200)
  const h = JSON.parse(r.body).headers
  assert.equal(h.cookie, undefined)
  assert.equal(h["x-trim-userid"], undefined)
  assert.equal(h["x-trim-isadmin"], undefined)
  assert.equal(h["x-forwarded-for"], undefined)
  assert.equal(h["x-real-ip"], undefined)
  assert.equal(h.forwarded, undefined)
  assert.equal(h["x-forwarded-proto"], "https")
  assert.ok(h["x-forwarded-host"])
})

test("cross-site state-changing requests are rejected", async () => {
  const cross = await request(`${PREFIX}/api/session`, {
    method: "POST",
    headers: { ...admin, "content-type": "application/json", origin: "https://evil.example", "sec-fetch-site": "cross-site" },
    body: "{}",
  })
  assert.equal(cross.status, 403)

  // Old browsers without Sec-Fetch-Site: a forged Origin+Referer pair must not pass.
  const spoof = await request(`${PREFIX}/api/session`, {
    method: "POST",
    headers: { ...admin, "content-type": "application/json", origin: "https://evil.example", referer: "https://evil.example/app/opencode-fnos/x" },
    body: "{}",
  })
  assert.equal(spoof.status, 403)

  const same = await request(`${PREFIX}/api/session`, {
    method: "POST",
    headers: { ...admin, "content-type": "application/json", origin: `http://127.0.0.1:${gwPort}`, "sec-fetch-site": "same-origin" },
    body: "{}",
  })
  assert.equal(same.status, 200)
})

test("port-less fnOS Host accepts a matching Origin but rejects an explicit cross-site Origin", async () => {
  const body = "{}"
  const raw = (origin, extra = []) => [
    `POST ${PREFIX}/api/session HTTP/1.1`,
    "Host: 127.0.0.1",
    "X-Trim-Isadmin: true",
    "X-Trim-Userid: 1000",
    `Origin: ${origin}`,
    ...extra,
    "Content-Type: application/json",
    `Content-Length: ${Buffer.byteLength(body)}`,
    "", body,
  ].join("\r\n")

  // fnOS nginx forwards Host without its port and can strip Sec-Fetch-Site.
  const sameHost = await rawRequest(raw(`http://127.0.0.1:${gwPort}`))
  assert.match(sameHost, /^HTTP\/1\.1 200/)

  const cross = await rawRequest(raw("https://evil.example", ["Sec-Fetch-Site: cross-site"]))
  assert.match(cross, /^HTTP\/1\.1 403/)
})

test("cross-origin WebSocket upgrade is rejected", async () => {
  const raw = [
    `GET ${PREFIX}/ws HTTP/1.1`,
    `Host: 127.0.0.1:${gwPort}`,
    "Upgrade: websocket",
    "Connection: Upgrade",
    "X-Trim-Isadmin: true",
    "X-Trim-Userid: 1000",
    "Origin: https://evil.example",
    "Sec-Fetch-Site: cross-site",
    "", "",
  ].join("\r\n")
  const resp = await rawRequest(raw)
  assert.match(resp, /^HTTP\/1\.1 403/)
})

test("same-origin WebSocket upgrade is proxied", async () => {
  const raw = [
    `GET ${PREFIX}/ws HTTP/1.1`,
    `Host: 127.0.0.1:${gwPort}`,
    "Upgrade: websocket",
    "Connection: Upgrade",
    "X-Trim-Isadmin: true",
    "X-Trim-Userid: 1000",
    `Origin: http://127.0.0.1:${gwPort}`,
    `Referer: http://127.0.0.1:${gwPort}${PREFIX}/`,
    "", "",
  ].join("\r\n")
  const resp = await rawRequest(raw)
  assert.match(resp, /^HTTP\/1\.1 101/)
})

test("WebSocket upgrade accepts a port-less fnOS-style Host without Referer", async () => {
  const raw = [
    `GET ${PREFIX}/ws HTTP/1.1`,
    "Host: 127.0.0.1",
    "Upgrade: websocket",
    "Connection: Upgrade",
    "X-Trim-Isadmin: true",
    "X-Trim-Userid: 1000",
    `Origin: http://127.0.0.1:${gwPort}`,
    "", "",
  ].join("\r\n")
  const resp = await rawRequest(raw)
  assert.match(resp, /^HTTP\/1\.1 101/)
})

test("settings snapshot: per-user file, 0600/0700, bootstrap restore", async () => {
  const body = JSON.stringify({ values: { "settings.v3": '{"theme":"dark"}', "opencode.global.dat:theme": "dark" } })
  const save = await request(`${PREFIX}/__gateway/ui-settings`, {
    method: "PUT",
    headers: { ...admin, "content-type": "application/json", "sec-fetch-site": "same-origin", "x-fnos-adapter": "ui-sync", referer: appReferer() },
    body,
  })
  assert.equal(save.status, 200)
  const file = path.join(tmp, "var", "settings", "ui-1000.json")
  const mode = fs.statSync(file).mode & 0o777
  const dirMode = fs.statSync(path.dirname(file)).mode & 0o777
  assert.equal(mode, 0o600)
  assert.equal(dirMode, 0o700)

  const boot = await request(`${PREFIX}/__gateway/ui-settings-bootstrap.js`, { headers: admin })
  assert.equal(boot.status, 200)
  assert.match(boot.body, /"settings\.v3":"\{\\"theme\\":\\"dark\\"\}"/)
})

test("concurrent settings writes do not lose keys", async () => {
  const writes = []
  for (let i = 0; i < 10; i++) {
    writes.push(request(`${PREFIX}/__gateway/ui-settings`, {
      method: "PUT",
      headers: { ...admin, "content-type": "application/json", "sec-fetch-site": "same-origin", "x-fnos-adapter": "ui-sync", referer: appReferer() },
      body: JSON.stringify({ values: { [`opencode.global.dat:test${i}`]: `value-${i}` } }),
    }))
  }
  const results = await Promise.all(writes)
  for (const r of results) assert.equal(r.status, 200)
  const snap = JSON.parse(fs.readFileSync(path.join(tmp, "var", "settings", "ui-1000.json"), "utf8"))
  for (let i = 0; i < 10; i++) assert.equal(snap.values[`opencode.global.dat:test${i}`], `value-${i}`)
})

test("settings writes require a user id (no shared default snapshot)", async () => {
  const r = await request(`${PREFIX}/__gateway/ui-settings`, {
    method: "PUT",
    headers: { "x-trim-isadmin": "true", "content-type": "application/json", "sec-fetch-site": "same-origin", "x-fnos-adapter": "ui-sync", referer: appReferer() },
    body: JSON.stringify({ values: { "settings.v3": "{}" } }),
  })
  assert.equal(r.status, 400)
  assert.equal(fs.existsSync(path.join(tmp, "var", "settings", "ui-default.json")), false)
})

test("adapter writes without the x-fnos-adapter header are rejected", async () => {
  const r = await request(`${PREFIX}/__gateway/ui-settings`, {
    method: "PUT",
    headers: { ...admin, "content-type": "application/json", "sec-fetch-site": "same-origin" },
    body: JSON.stringify({ values: { "settings.v3": "{}" } }),
  })
  assert.equal(r.status, 403)
})

test("adapter writes without Referer are accepted (upstream meta no-referrer)", async () => {
  const r = await request(`${PREFIX}/__gateway/ui-settings`, {
    method: "PUT",
    headers: { ...admin, "content-type": "application/json", "sec-fetch-site": "same-origin", "x-fnos-adapter": "ui-sync" },
    body: JSON.stringify({ values: { "settings.v3": '{"theme":"light"}' } }),
  })
  assert.equal(r.status, 200)
})

test("adapter writes from another app's page are rejected", async () => {
  const r = await request(`${PREFIX}/__gateway/ui-settings`, {
    method: "PUT",
    headers: { ...admin, "content-type": "application/json", "sec-fetch-site": "same-origin", "x-fnos-adapter": "ui-sync", referer: `http://127.0.0.1:${gwPort}/app/other-app/index.html` },
    body: JSON.stringify({ values: { "settings.v3": "{}" } }),
  })
  assert.equal(r.status, 403)
})

test("oversized settings body gets 413 and closes the connection", async () => {
  const big = "x".repeat(1024 * 1024 + 1024)
  const raw = [
    `PUT ${PREFIX}/__gateway/ui-settings HTTP/1.1`,
    `Host: 127.0.0.1:${gwPort}`,
    "X-Trim-Isadmin: true",
    "X-Trim-Userid: 1000",
    "Content-Type: application/json",
    "Sec-Fetch-Site: same-origin",
    "X-Fnos-Adapter: ui-sync",
    `Referer: http://127.0.0.1:${gwPort}${PREFIX}/`,
    `Content-Length: ${big.length}`,
    "Connection: keep-alive",
    "", big,
  ].join("\r\n")
  const resp = await rawRequest(raw, 5000)
  assert.match(resp, /^HTTP\/1\.1 413/)
  assert.match(resp, /connection: close/i)
})

test("upstream child env: rotated password, no gateway or password-file vars", async () => {
  const dump = path.join(tmp, "child-env.txt")
  await waitFor(() => fs.existsSync(dump), "child env dump")
  const childEnv = Object.fromEntries(
    fs.readFileSync(dump, "utf8").split("\n").filter((l) => l.includes("=")).map((l) => {
      const i = l.indexOf("=")
      return [l.slice(0, i), l.slice(i + 1)]
    }),
  )
  assert.ok(childEnv.OPENCODE_PASSWORD)
  assert.notEqual(childEnv.OPENCODE_PASSWORD, "test-password")
  assert.equal(fs.readFileSync(path.join(tmp, "password"), "utf8").trim(), childEnv.OPENCODE_PASSWORD)
  assert.equal(childEnv.OPENCODE_PASSWORD_FILE, undefined)
  for (const key of Object.keys(childEnv)) assert.ok(!key.startsWith("GATEWAY_"), `leaked ${key}`)
})

test("upstream log lines are redacted", async () => {
  const logFile = path.join(tmp, "var", "logs", "gateway.log")
  await waitFor(() => fs.existsSync(logFile) && fs.readFileSync(logFile, "utf8").includes("secret probe"), "upstream log line")
  const text = fs.readFileSync(logFile, "utf8")
  assert.ok(!text.includes("sk-abcdefghijklmnopqrstuvwxyz"), "api key leaked into log")
  assert.ok(!text.includes("Bearer abcdefghijklmnop"), "bearer token leaked into log")
  assert.match(text, /\[REDACTED\]/)
})

test("concurrent restarts converge to one running upstream", async () => {
  const headers = { ...admin, "sec-fetch-site": "same-origin", "x-fnos-adapter": "ui-restart", referer: appReferer() }
  const [a, b] = await Promise.all([
    request(`${PREFIX}/__gateway/restart`, { method: "POST", headers }),
    request(`${PREFIX}/__gateway/restart`, { method: "POST", headers }),
  ])
  assert.equal(a.status, 202)
  assert.equal(b.status, 202)
  await waitFor(async () => {
    const h = await request(`${PREFIX}/__gateway/health`)
    return h.status === 200 && JSON.parse(h.body).upstream === "running"
  }, "upstream running after concurrent restarts")
})
