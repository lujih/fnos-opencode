#!/usr/bin/env node
// 端到端回归（真实上游二进制）：隔离网关 + 无头 Chromium，双 origin 验证 fnOS 设置同步。
// 与 ui-settings-sync.mjs 的 mock 测试互补：这里使用仓库内的真实 OpenCode 2.6.7 二进制，
// 其 HTML 带 <meta name="referrer" content="no-referrer">，可捕获依赖 Referer 的回归。
//
// 用法: node tests/e2e/ui-settings-sync-real.mjs
//   CHROME=/path/to/chrome  指定浏览器（默认取本机 Playwright 缓存）
//   需要 Chromium/Chrome、node 24，以及 apps/opencode-fnos/app/server/opencode（fetch-upstream 生成）；
//   缺浏览器或缺少二进制时 SKIP。
import { spawn } from "node:child_process"
import fs from "node:fs"
import http from "node:http"
import os from "node:os"
import path from "node:path"
import { fileURLToPath } from "node:url"

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..")
const GATEWAY = path.join(ROOT, "packages/opencode-gateway/gateway-proxy.mjs")
const PREFIX = "/app/opencode-fnos"
const NODE = process.execPath
const CHROME = process.env.CHROME || "/vol1/@appshare/fn-deepseek-harness/.cache/ms-playwright/chromium-1255/chrome-linux64/chrome"
const ADMIN = { "x-trim-isadmin": "true", "x-trim-userid": "1000", "x-trim-username": "e2e" }

const sleep = (ms) => new Promise((r) => setTimeout(r, ms))
function check(name, cond, detail = "") {
  if (!cond) throw new Error(`FAIL ${name} ${detail}`)
  console.log(`ok   ${name}`)
}
async function waitFor(fn, what, timeout = 60000) {
  const end = Date.now() + timeout
  while (Date.now() < end) {
    try { if (await fn()) return } catch {}
    await sleep(150)
  }
  throw new Error(`timeout: ${what}`)
}
async function freePort() {
  const srv = http.createServer()
  await new Promise((r) => srv.listen(0, "127.0.0.1", r))
  const { port } = srv.address()
  await new Promise((r) => srv.close(r))
  return port
}
async function getJson(url, method = "GET") {
  const res = await fetch(url, { method })
  if (!res.ok) throw new Error(`${method} ${url}: ${res.status}`)
  return res.json()
}

class Cdp {
  constructor(ws) {
    this.ws = ws
    this.nextId = 0
    this.pending = new Map()
    this.events = new Map()
    ws.addEventListener("message", (ev) => {
      const msg = JSON.parse(ev.data)
      if (msg.id) {
        const p = this.pending.get(msg.id)
        if (!p) return
        this.pending.delete(msg.id)
        msg.error ? p.reject(new Error(`CDP ${msg.error.message}`)) : p.resolve(msg.result)
      } else {
        const list = this.events.get(msg.method) || []
        list.push(msg.params)
        this.events.set(msg.method, list)
      }
    })
  }
  static async connect(url) {
    const ws = new WebSocket(url)
    await new Promise((resolve, reject) => {
      ws.addEventListener("open", resolve, { once: true })
      ws.addEventListener("error", () => reject(new Error("CDP websocket error")), { once: true })
    })
    return new Cdp(ws)
  }
  send(method, params = {}) {
    const id = ++this.nextId
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject })
      this.ws.send(JSON.stringify({ id, method, params }))
    })
  }
  async waitEvent(name, timeout = 15000) {
    const end = Date.now() + timeout
    while (Date.now() < end) {
      const list = this.events.get(name)
      if (list && list.length) return list.shift()
      await sleep(50)
    }
    throw new Error(`timeout waiting for ${name}`)
  }
  close() { try { this.ws.close() } catch {} }
}

async function evaluate(cdp, expression) {
  const r = await cdp.send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true })
  if (r.exceptionDetails) throw new Error(`evaluate failed: ${r.exceptionDetails.text || ""}`)
  return r.result.value
}

function pageErrors(cdp) {
  const out = []
  for (const e of cdp.events.get("Runtime.exceptionThrown") || []) out.push(`exception: ${e.exceptionDetails?.text || ""}`)
  for (const e of cdp.events.get("Log.entryAdded") || []) {
    if (e.entry.level !== "error") continue
    // 浏览器自动请求的 /favicon.ico 不属于应用路径；网关返回 404 属预期。
    if (String(e.entry.url || "").endsWith("/favicon.ico")) continue
    out.push(`console: ${e.entry.text}`)
  }
  for (const e of cdp.events.get("Network.responseReceived") || []) {
    if (e.response && e.response.status >= 400 && !e.response.url.endsWith("/favicon.ico")) out.push(`http ${e.response.status}: ${e.response.url}`)
  }
  return out
}

// --- 隔离环境 ---------------------------------------------------------------
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "fnos-e2e-"))
const children = []
let gatewayLog = ""

async function main() {
  if (!fs.existsSync(CHROME)) {
    console.log(`SKIP: Chromium not found at ${CHROME} (set CHROME to run this e2e test)`)
    process.exitCode = 0
    return
  }
  const realBin = path.join(ROOT, "apps/opencode-fnos/app/server/opencode")
  if (!fs.existsSync(realBin)) {
    console.log("SKIP: real opencode binary missing (run scripts/fetch-upstream.sh)")
    process.exitCode = 0
    return
  }
  fs.mkdirSync(path.join(tmp, "var"), { recursive: true })
  fs.mkdirSync(path.join(tmp, "tmp"), { recursive: true })
  fs.writeFileSync(path.join(tmp, "password"), "e2e-password")
  const upPort = await freePort()

  // 隔离网关
  const gwPort = await freePort()
  const gateway = spawn(NODE, [GATEWAY], {
    detached: true,
    env: {
      PATH: process.env.PATH,
      HOME: path.join(tmp, "home"),
      XDG_CONFIG_HOME: path.join(tmp, "var", "config"),
      XDG_DATA_HOME: path.join(tmp, "var", "data"),
      XDG_STATE_HOME: path.join(tmp, "var", "state"),
      XDG_CACHE_HOME: path.join(tmp, "var", "cache"),
      TMPDIR: path.join(tmp, "tmp"),
      GATEWAY_DEBUG_TCP: String(gwPort),
      GATEWAY_PREFIX: PREFIX,
      GATEWAY_DEV_BYPASS_ADMIN: "1",
      OPENCODE_UPSTREAM: `127.0.0.1:${upPort}`,
      OPENCODE_PASSWORD_FILE: path.join(tmp, "password"),
      OPENCODE_BIN: realBin,
      TRIM_PKGVAR: path.join(tmp, "var"),
      TRIM_PKGTMP: path.join(tmp, "tmp"),
      TRIM_APPDEST: path.join(tmp, "appdest"),
      GATEWAY_VERSION: "2.6.7-2-e2e",
      OPENCODE_UPSTREAM_VERSION: "2.6.7",
    },
    stdio: ["ignore", "pipe", "pipe"],
  })
  children.push(gateway)
  gateway.stdout.on("data", () => {})
  gateway.stderr.on("data", () => {})
  await waitFor(async () => (await fetch(`http://127.0.0.1:${gwPort}${PREFIX}/__gateway/health`)).ok, "gateway health")
  await waitFor(async () => {
    const d = await (await fetch(`http://127.0.0.1:${gwPort}${PREFIX}/__gateway/health`)).json()
    return d.upstream === "running"
  }, "real upstream running", 120000)

  // 无头 Chromium
  const debugPort = await freePort()
  const chrome = spawn(CHROME, [
    "--headless=new", "--no-sandbox", "--disable-gpu", "--disable-dev-shm-usage",
    `--remote-debugging-port=${debugPort}`,
    `--user-data-dir=${path.join(tmp, "chrome-profile")}`,
    "--host-resolver-rules=MAP localhost 127.0.0.1",
    "about:blank",
  ], { detached: true, stdio: ["ignore", "ignore", "pipe"] })
  children.push(chrome)
  chrome.stderr.on("data", () => {})
  await waitFor(async () => (await fetch(`http://127.0.0.1:${debugPort}/json/version`)).ok, "chrome debug port")

  const pages = []
  async function openPage(url) {
    const info = await getJson(`http://127.0.0.1:${debugPort}/json/new?${encodeURIComponent("about:blank")}`, "PUT")
    const cdp = await Cdp.connect(info.webSocketDebuggerUrl)
    pages.push(cdp)
    await cdp.send("Page.enable")
    await cdp.send("Runtime.enable")
    await cdp.send("Log.enable")
    await cdp.send("Network.enable")
    await cdp.send("Network.setExtraHTTPHeaders", { headers: ADMIN })
    cdp.events.delete("Page.loadEventFired")
    const loaded = cdp.waitEvent("Page.loadEventFired")
    await cdp.send("Page.navigate", { url })
    await loaded
    return cdp
  }
  const originA = `http://127.0.0.1:${gwPort}${PREFIX}/`
  const originB = `http://localhost:${gwPort}${PREFIX}/`

  // A：写入 localStorage，等待同步到 NAS 快照
  const a = await openPage(originA)
  await waitFor(async () => evaluate(a, "!!window.__FNOS_UI_SYNC__"), "sync bootstrap A", 60000)
  check("A 使用 x-trim-userid", (await evaluate(a, "window.__FNOS_UI_SYNC__.uid")) === "1000")
  await evaluate(a, `localStorage.setItem("settings.v3", '{"theme":"dark"}'); localStorage.setItem("opencode.global.dat:theme", "dark"); true`)
  const snapshot = path.join(tmp, "var", "settings", "ui-1000.json")
  await waitFor(() => {
    if (!fs.existsSync(snapshot)) return false
    const d = JSON.parse(fs.readFileSync(snapshot, "utf8"))
    return d.values["settings.v3"] === '{"theme":"dark"}' && d.values["opencode.global.dat:theme"] === "dark"
  }, "NAS snapshot saved")
  check("A 的设置已保存到 NAS 快照", true)

  // B：另一个 origin，应从 NAS 快照恢复
  const b = await openPage(originB)
  await waitFor(async () => evaluate(b, "!!window.__FNOS_UI_SYNC__"), "sync bootstrap B", 60000)
  check("B bootstrap applied=true", (await evaluate(b, "window.__FNOS_UI_SYNC__.applied")) === true)
  check("B 恢复 settings.v3", (await evaluate(b, 'localStorage.getItem("settings.v3")')) === '{"theme":"dark"}')
  check("B 恢复自定义键", (await evaluate(b, 'localStorage.getItem("opencode.global.dat:theme")')) === "dark")

  for (const [name, cdp] of [["A", a], ["B", b]]) {
    const errs = pageErrors(cdp)
    console.log(`${name} page errors:`, errs.length ? errs.slice(0, 5).join(" | ") : "none")
  }
  console.log("== e2e passed ==")
}

try {
  await main()
} catch (err) {
  console.error(String(err && err.stack || err))
  try {
    gatewayLog = fs.readFileSync(path.join(tmp, "var", "logs", "gateway.log"), "utf8")
    console.error("--- gateway.log (tail) ---\n" + gatewayLog.split("\n").slice(-30).join("\n"))
  } catch {}
  process.exitCode = 1
} finally {
  for (const child of children) {
    try { process.kill(-child.pid, "SIGKILL") } catch {}
  }
  fs.rmSync(tmp, { recursive: true, force: true })
}
