#!/usr/bin/env node
/**
 * Fncode for OpenCode — fnOS unified-gateway adapter
 *
 * Zero-dependency ESM (Node >= 24 built-ins only), distributed as a single file in the FPK.
 *
 * Responsibilities:
 *  - Reverse proxy the upstream Web UI and API (HTTP + WebSocket) under /app/opencode-fnos
 *    to the loopback `opencode serve` (as of OpenCode 2.6.1 the Rune Web UI is embedded in
 *    and served by the upstream binary itself; the gateway no longer hosts static UI files)
 *  - Inject Basic auth; enforce admin-only access via X-Trim-Isadmin
 *  - Restore/sync browser UI settings from a per-user NAS snapshot before the UI boots
 *  - Same-origin credentials are sent natively by OpenCode >= 2.6.3 (upstream #72149); the
 *    earlier adapter fetch shim is removed. The injected adapter script now only carries
 *    settings sync and the fnOS-specific write-adapter header.
 *  - Local routes: /__gateway/{about,health,restart,diagnostics,ui-settings,...}
 *  - Supervise the upstream process (exponential backoff, recovery page)
 *  - Listen on a Unix socket (production) and/or a loopback TCP port (development)
 *
 * This file is the source of truth; scripts/build-fpk.sh copies it to app/server/gateway-proxy.mjs.
 */
import http from "node:http"
import fs from "node:fs"
import fsp from "node:fs/promises"
import path from "node:path"
import net from "node:net"
import zlib from "node:zlib"
import crypto from "node:crypto"
import { spawn } from "node:child_process"

// ---------------------------------------------------------------------------
// configuration
// ---------------------------------------------------------------------------
const env = process.env
const PREFIX = normalizePrefix(env.GATEWAY_PREFIX || "/app/opencode-fnos")
const SOCKET_PATH = env.GATEWAY_SOCKET || ""
const DEBUG_TCP = env.GATEWAY_DEBUG_TCP ? Number(env.GATEWAY_DEBUG_TCP) : 0
const DEV_BYPASS_ADMIN = env.GATEWAY_DEV_BYPASS_ADMIN === "1"
const UPSTREAM = parseUpstream(env.OPENCODE_UPSTREAM || "127.0.0.1:4096")
const UPSTREAM_HOST = UPSTREAM.host
const UPSTREAM_PORT = UPSTREAM.port
const PASSWORD_FILE = env.OPENCODE_PASSWORD_FILE || ""
const OPENCODE_BIN = env.OPENCODE_BIN || ""
const PKGVAR = env.TRIM_PKGVAR || "/tmp/opencode-fnos"
const LOG_DIR = path.join(PKGVAR, "logs")
const LOG_FILE = path.join(LOG_DIR, "gateway.log")
const SETTINGS_DIR = path.join(PKGVAR, "settings")
const SETTINGS_META_KEY = "fnos.ui-sync.meta"
const MAX_SETTINGS_BYTES = 1024 * 1024
const MAX_HTML_BYTES = 5 * 1024 * 1024
const MAX_LOG_BYTES = 5 * 1024 * 1024
const VERSION = env.GATEWAY_VERSION || "1.0.17"
const UPSTREAM_VERSION = env.OPENCODE_UPSTREAM_VERSION || "unknown"
const MAX_RESTARTS = Number(env.GATEWAY_MAX_RESTARTS || 5)
const KEEPALIVE_MS = Number(env.GATEWAY_SSE_KEEPALIVE_MS || 15000)
const WS_PING_MS = Number(env.GATEWAY_WS_PING_MS || 30000)
// Diagnostic build only: append redacted per-request facts so an administrator can
// determine why the fnOS gateway rejected a request. Never logs header values.
const REQUEST_DIAG = env.GATEWAY_REQUEST_DIAG || (env.OPENCODE_FNOS_DIAG === "1" ? "/tmp/opencode-fnos-request-diag.log" : "")

if (!SOCKET_PATH && !DEBUG_TCP) {
  console.error("[gateway] missing GATEWAY_SOCKET (or GATEWAY_DEBUG_TCP for development)")
  process.exit(1)
}
if (!PASSWORD_FILE || !fs.existsSync(PASSWORD_FILE)) {
  console.error(`[gateway] missing password file: ${PASSWORD_FILE}`)
  process.exit(1)
}

let PASSWORD = fs.readFileSync(PASSWORD_FILE, "utf8").trim()
if (!PASSWORD) {
  console.error("[gateway] empty password")
  process.exit(1)
}
let BASIC_AUTH = basicAuth(PASSWORD)

function basicAuth(password) {
  return "Basic " + Buffer.from(`opencode:${password}`, "utf8").toString("base64")
}

// Rotate the upstream password on every upstream start: it is exported to the
// upstream process (and therefore to its tools/MCP/terminal children), so a
// leaked value must not stay valid after a restart. The file is rewritten
// atomically because cmd/main re-reads it for the readiness probe.
function rotatePassword() {
  const next = crypto.randomBytes(24).toString("base64url")
  const tmp = `${PASSWORD_FILE}.${process.pid}.tmp`
  try {
    fs.writeFileSync(tmp, next + "\n", { mode: 0o600 })
    fs.renameSync(tmp, PASSWORD_FILE)
  } catch (err) {
    try { fs.rmSync(tmp, { force: true }) } catch {}
    log("ERROR", "password rotation failed; keeping current password", { error: String(err.message || err) })
    return false
  }
  PASSWORD = next
  BASIC_AUTH = basicAuth(next)
  return true
}

fs.mkdirSync(LOG_DIR, { recursive: true })
let logBytes = 0
try {
  logBytes = fs.statSync(LOG_FILE).size
} catch {}

// ---------------------------------------------------------------------------
// logging
// ---------------------------------------------------------------------------
function rotateLog() {
  try {
    fs.rmSync(LOG_FILE + ".1", { force: true })
    fs.renameSync(LOG_FILE, LOG_FILE + ".1")
    logBytes = 0
  } catch {}
}
if (logBytes > MAX_LOG_BYTES) rotateLog()

function redact(value) {
  let s = String(value)
  if (PASSWORD) s = s.split(PASSWORD).join("[REDACTED]")
  s = s.replace(/\bBearer\s+[A-Za-z0-9._~+/-]{8,}=*/g, "Bearer [REDACTED]")
  s = s.replace(/\bsk-[A-Za-z0-9_-]{16,}/g, "[REDACTED]")
  s = s.replace(/((?:proxy-)?authorization\s*[:=]\s*)(?:bearer|basic)?\s*[^\s"',]+/gi, "$1[REDACTED]")
  return s
}

function log(level, msg, extra) {
  const line = `${new Date().toISOString()} [${level}] ${redact(msg)}${extra ? " " + redact(JSON.stringify(extra)) : ""}\n`
  if (level === "ERROR") process.stderr.write(line)
  try {
    fs.appendFileSync(LOG_FILE, line)
    logBytes += Buffer.byteLength(line)
    if (logBytes > MAX_LOG_BYTES) rotateLog()
  } catch {}
}

// ---------------------------------------------------------------------------
// utils
// ---------------------------------------------------------------------------
function normalizePrefix(value) {
  const p = String(value || "").trim()
  if (!p || p === "/") return ""
  return "/" + p.replace(/^\/+|\/+$/g, "")
}

function parseUpstream(value) {
  const m = /^([^:]+):(\d+)$/.exec(String(value).trim())
  if (!m) return { host: "127.0.0.1", port: 4096 }
  return { host: m[1], port: Number(m[2]) }
}

function authorizedDirectoryAccess() {
  const checkedAt = new Date().toISOString()
  return AUTHORIZED_PATHS.map((dir) => {
    const info = { path: dir, checkedAt }
    try {
      info.exists = fs.existsSync(dir)
    } catch {
      info.exists = false
    }
    if (!info.exists) {
      info.readable = false
      info.writable = false
      return info
    }
    try {
      fs.accessSync(dir, fs.constants.R_OK | fs.constants.X_OK)
      info.readable = true
    } catch (err) {
      info.readable = false
      info.readError = String(err.code || err.message || err)
    }
    try {
      fs.accessSync(dir, fs.constants.W_OK)
      info.writable = true
    } catch (err) {
      info.writable = false
      info.writeError = String(err.code || err.message || err)
    }
    return info
  })
}

const SETTINGS_BOOTSTRAP_URL = `${PREFIX}/__gateway/ui-settings-bootstrap.js`

// Adapter-only injection: the upstream Web UI files are never modified. The gateway adds one
// same-origin script into the proxied HTML so UI preferences can be restored from the NAS
// before the Rune Web UI starts. Since OpenCode 2.6.1 the upstream HTML has no explicit <head>
// tag (the browser creates an implicit head), so fall back to the <html> opening tag.
function injectSettingsSync(html) {
  const tag = `<script src="${SETTINGS_BOOTSTRAP_URL}"></script>`
  if (/<head\b[^>]*>/i.test(html)) return html.replace(/<head\b[^>]*>/i, (m) => `${m}\n${tag}`)
  if (/<html\b[^>]*>/i.test(html)) return html.replace(/<html\b[^>]*>/i, (m) => `${m}\n${tag}`)
  log("ERROR", "upstream HTML has no <head>/<html>; settings sync script not injected")
  return html
}

/** Request path → normalized prefix-relative path, or null when outside the prefix / unsafe. */
/** Encode a decoded relative path segment-by-segment for the upstream HTTP request line. */
function encodeRelativePath(rel) {
  try {
    return rel
      .split("/")
      .map((segment, index) => (index === 0 ? "" : encodeURIComponent(segment)))
      .join("/") || "/"
  } catch {
    return null
  }
}

function resolvePath(rawUrl) {
  if (!rawUrl || rawUrl === "*") return null
  const raw = rawUrl.split("?")[0].split("#")[0]
  let decoded
  try {
    decoded = decodeURIComponent(raw)
  } catch {
    return null
  }
  if (decoded.includes("\0") || decoded.includes("\\")) return null
  const normalized = path.posix.normalize(decoded)
  if (PREFIX && normalized !== PREFIX && !normalized.startsWith(PREFIX + "/")) return null
  const rest = normalized.slice(PREFIX.length) || "/"
  if (rest.split("/").some((segment) => segment === "..")) return null
  const rel = rest.startsWith("/") ? rest : `/${rest}`
  const decodedRel = rel === "" ? "/" : rel
  const encodedRel = encodeRelativePath(decodedRel)
  if (!encodedRel) return null
  return { rel: decodedRel, encodedRel, rawPrefixPath: normalized }
}

function isApiPath(rel) {
  return rel === "/api" || rel.startsWith("/api/") || rel === "/auth" || rel.startsWith("/auth/") || rel === "/openapi.json"
}

function sendText(res, status, message, contentType = "text/plain; charset=utf-8") {
  const body = Buffer.from(message)
  res.writeHead(status, { "content-type": contentType, "content-length": String(body.length) })
  res.end(body)
}

// ---------------------------------------------------------------------------
// reverse proxy (HTTP)
// ---------------------------------------------------------------------------
const HOP_BY_HOP = new Set([
  "connection",
  "keep-alive",
  "proxy-authenticate",
  "proxy-authorization",
  "te",
  "trailer",
  "transfer-encoding",
  "upgrade",
  "proxy-connection",
])

function proxyRequestHeaders(req, { identityEncoding = true, stripConditional = false } = {}) {
  const headers = {}
  for (const [k, v] of Object.entries(req.headers)) {
    const lower = k.toLowerCase()
    // Strip hop-by-hop, client-supplied forwarding headers, the NAS session cookie and
    // fnOS identity headers: upstream only needs the gateway's own trusted values.
    if (HOP_BY_HOP.has(lower)) continue
    if (lower === "cookie" || lower.startsWith("x-trim-")) continue
    if (["forwarded", "x-forwarded-for", "x-forwarded-host", "x-forwarded-port", "x-forwarded-server", "x-real-ip", "x-forwarded-proto"].includes(lower)) continue
    headers[k] = v
  }
  // Upstream runs on loopback and performs Origin/Host checks for CSRF/PTY tickets.
  // The gateway is the trust boundary (NAS session + admin check), so present a
  // consistent loopback origin to upstream and keep the real host in X-Forwarded-*.
  headers.host = `${UPSTREAM_HOST}:${UPSTREAM_PORT}`
  headers["x-forwarded-host"] = String(req.headers.host || headers.host)
  headers.authorization = BASIC_AUTH
  if (identityEncoding) headers["accept-encoding"] = "identity"
  headers["x-forwarded-proto"] = String(req.headers["x-forwarded-proto"] || "").toLowerCase() === "https" ? "https" : "http"
  if (req.headers.origin) headers.origin = `http://${UPSTREAM_HOST}:${UPSTREAM_PORT}`
  if (stripConditional) {
    delete headers["if-none-match"]
    delete headers["if-modified-since"]
  }
  return headers
}

function decodeBody(buffer, encoding) {
  const enc = String(encoding || "").toLowerCase().trim()
  if (!enc || enc === "identity") return buffer
  if (enc === "gzip" || enc === "x-gzip") return zlib.gunzipSync(buffer)
  if (enc === "deflate") return zlib.inflateSync(buffer)
  if (enc === "br") return zlib.brotliDecompressSync(buffer)
  if (enc === "zstd" && typeof zlib.zstdDecompressSync === "function") return zlib.zstdDecompressSync(buffer)
  throw new Error(`unsupported content-encoding: ${enc}`)
}

function proxyResponseHeaders(upstreamHeaders, { stream = false } = {}) {
  const headers = {}
  for (const [k, v] of Object.entries(upstreamHeaders)) {
    if (HOP_BY_HOP.has(k.toLowerCase())) continue
    if (stream && k.toLowerCase() === "content-length") continue
    headers[k] = v
  }
  headers["x-content-type-options"] = "nosniff"
  return headers
}

function isHtmlRequest(req) {
  const accept = String(req.headers.accept || "")
  return accept.includes("text/html")
}

function proxyHttp(req, res, upstreamPath, { identityEncoding = true, injectHtml = false } = {}) {
  let settled = false
  const upstreamReq = http.request(
    {
      host: UPSTREAM_HOST,
      port: UPSTREAM_PORT,
      path: upstreamPath,
      method: req.method,
      headers: proxyRequestHeaders(req, { identityEncoding, stripConditional: injectHtml }),
    },
    (upstreamRes) => {
      settled = true
      upstreamReq.setTimeout(0)
      const contentType = String(upstreamRes.headers["content-type"] || "").toLowerCase()
      const isSse = contentType.includes("text/event-stream")
      const isHtml = injectHtml && contentType.includes("text/html")
      if (isHtml && req.method !== "HEAD") {
        // Buffer HTML only (small) so the settings-sync adapter script can be injected.
        const chunks = []
        let htmlBytes = 0
        upstreamRes.on("data", (chunk) => {
          htmlBytes += chunk.length
          if (htmlBytes > MAX_HTML_BYTES) {
            upstreamRes.destroy(new Error("upstream html too large"))
            return
          }
          chunks.push(chunk)
        })
        upstreamRes.on("error", (err) => {
          log("ERROR", "upstream html stream error", { error: String(err.message || err) })
          if (!res.headersSent) sendText(res, 502, "bad gateway")
          else res.destroy()
        })
        upstreamRes.on("end", () => {
          if (res.writableEnded) return
          let raw = Buffer.concat(chunks)
          let injected = true
          try {
            raw = decodeBody(raw, upstreamRes.headers["content-encoding"])
          } catch (err) {
            injected = false
            log("ERROR", "html decompress failed; pass-through without sync injection", { error: String(err.message || err) })
          }
          let out = raw
          if (injected) {
            try {
              out = Buffer.from(injectSettingsSync(raw.toString("utf8")), "utf8")
            } catch (err) {
              log("ERROR", "html inject failed", { error: String(err.message || err) })
              out = raw
            }
          }
          const headers = proxyResponseHeaders(upstreamRes.headers)
          delete headers["content-encoding"]
          delete headers["content-length"]
          delete headers["etag"]
          headers["content-length"] = String(out.length)
          res.writeHead(upstreamRes.statusCode || 200, headers)
          res.end(out)
        })
        return
      }
      const headers = proxyResponseHeaders(upstreamRes.headers, { stream: isSse })
      if (isSse) {
        headers["cache-control"] = "no-cache, no-transform"
        headers["x-accel-buffering"] = "no"
      }
      res.writeHead(upstreamRes.statusCode || 502, headers)
      if (isSse) {
        res.flushHeaders?.()
        const keepalive = setInterval(() => {
          if (!res.writableEnded) res.write(": gateway keepalive\n\n")
        }, KEEPALIVE_MS)
        const cleanup = () => clearInterval(keepalive)
        upstreamRes.on("end", cleanup)
        upstreamRes.on("error", cleanup)
        res.on("close", cleanup)
      }
      upstreamRes.pipe(res)
    },
  )
  // Bound only the wait for response headers; SSE/streaming bodies may legitimately idle.
  upstreamReq.setTimeout(30000, () => upstreamReq.destroy(new Error("upstream response timeout")))
  upstreamReq.on("error", (err) => {
    if (settled) return
    settled = true
    log("ERROR", "upstream request failed", { path: upstreamPath, error: String(err.message || err) })
    if (isHtmlRequest(req)) sendRecovery(req, res)
    else sendJson(res, 502, { error: "bad_gateway", message: "OpenCode 服务不可用，请稍后重试或联系管理员。" })
  })
  req.on("aborted", () => upstreamReq.destroy())
  res.on("close", () => {
    if (!res.writableEnded) upstreamReq.destroy()
  })
  req.pipe(upstreamReq)
}

// ---------------------------------------------------------------------------
// reverse proxy (WebSocket upgrade)
// ---------------------------------------------------------------------------
function handleUpgrade(req, socket, head) {
  const parsed = resolvePath(req.url)
  if (!parsed) {
    socket.write("HTTP/1.1 404 Not Found\r\nConnection: close\r\n\r\n")
    return socket.destroy()
  }
  for (const name of ["x-trim-userid", "x-trim-isadmin", "x-trim-username"]) {
    if (hasDuplicateHeader(req, name)) {
      socket.write("HTTP/1.1 400 Bad Request\r\nConnection: close\r\n\r\n")
      return socket.destroy()
    }
  }
  if (!isAdminRequest(req)) {
    socket.write("HTTP/1.1 403 Forbidden\r\nConnection: close\r\n\r\n")
    return socket.destroy()
  }
  if (!isSameOriginUpgrade(req)) {
    log("WARN", "cross-origin websocket rejected", { origin: headerValue(req, "origin"), host: headerValue(req, "host"), site: headerValue(req, "sec-fetch-site") })
    socket.write("HTTP/1.1 403 Forbidden\r\nConnection: close\r\n\r\n")
    return socket.destroy()
  }
  if (parsed.rel.startsWith("/__gateway/")) {
    socket.write("HTTP/1.1 404 Not Found\r\nConnection: close\r\n\r\n")
    return socket.destroy()
  }
  const search = req.url.includes("?") ? req.url.slice(req.url.indexOf("?")) : ""
  const target = parsed.encodedRel + search
  const lines = [`GET ${target} HTTP/1.1`]
  for (let i = 0; i < req.rawHeaders.length; i += 2) {
    const key = req.rawHeaders[i]
    const value = req.rawHeaders[i + 1]
    const lower = key.toLowerCase()
    if (["connection", "upgrade", "host", "origin", "authorization", "proxy-connection"].includes(lower)) continue
    if (lower === "cookie" || lower.startsWith("x-trim-")) continue
    if (lower.startsWith("x-forwarded-") || lower === "forwarded" || lower === "x-real-ip") continue
    lines.push(`${key}: ${value}`)
  }
  const forwardedHost = String(req.headers.host || `${UPSTREAM_HOST}:${UPSTREAM_PORT}`)
  lines.push(`Host: ${UPSTREAM_HOST}:${UPSTREAM_PORT}`)
  lines.push(`X-Forwarded-Host: ${forwardedHost}`)
  lines.push(`X-Forwarded-Proto: ${String(req.headers["x-forwarded-proto"] || "").toLowerCase() === "https" ? "https" : "http"}`)
  if (req.headers.origin) lines.push(`Origin: http://${UPSTREAM_HOST}:${UPSTREAM_PORT}`)
  lines.push(`Authorization: ${BASIC_AUTH}`)
  lines.push("Connection: Upgrade")
  lines.push("Upgrade: websocket")
  const upstream = net.connect({ host: UPSTREAM_HOST, port: UPSTREAM_PORT }, () => {
    upstream.write(lines.join("\r\n") + "\r\n\r\n")
    if (head && head.length) upstream.write(head)
    upstream.pipe(socket)
    socket.pipe(upstream)
  })
  upstream.on("error", (err) => {
    log("ERROR", "websocket upstream error", { error: String(err.message || err) })
    socket.destroy()
  })
  socket.on("error", () => upstream.destroy())
  socket.on("close", () => upstream.destroy())
  upstream.on("close", () => socket.destroy())
  socket.setTimeout(0)
  upstream.setTimeout(0)
  upstream.setNoDelay(true)
  socket.setNoDelay(true)
  socket.setKeepAlive(true, WS_PING_MS)
  upstream.setKeepAlive(true, WS_PING_MS)
}

// ---------------------------------------------------------------------------
// admin / local routes
// ---------------------------------------------------------------------------
function headerValue(req, name) {
  const value = req.headers[name]
  if (Array.isArray(value)) return null // duplicated header: treat as invalid
  return typeof value === "string" ? value : null
}

/** Node joins most duplicate headers with ", "; rawHeaders is the only reliable check. */
function hasDuplicateHeader(req, name) {
  let count = 0
  for (let i = 0; i < req.rawHeaders.length; i += 2) {
    if (req.rawHeaders[i].toLowerCase() === name) count += 1
  }
  return count > 1
}

/** Browsers send Origin on state-changing requests; require it to match Host for local POST routes. */
function isSameOriginRequest(req) {
  const origin = headerValue(req, "origin")
  if (!origin) return true // non-browser/admin CLI (no Origin)
  // fnOS unified gateway authenticates by cookie and may forward a rewritten Host
  // (nginx sets Host $host, dropping the port; trim_http_cgi may rewrite it further).
  // Browsers cannot forge Sec-Fetch-Site, so a same-origin value is authoritative.
  const site = headerValue(req, "sec-fetch-site")
  if (site === "same-origin") return true
  // The adapter script sets this custom header. Cross-origin JS cannot attach it
  // without a CORS preflight, which this gateway never grants.
  const adapter = headerValue(req, "x-fnos-adapter")
  if (adapter === "ui-sync" || adapter === "ui-restart") return true
  const host = headerValue(req, "host")
  // Fallback for proxies that forward neither Sec-Fetch-Site nor custom headers:
  // the Referer must belong to the app origin derived from the trusted Host, not to
  // the (attacker-controlled) Origin header.
  const referer = headerValue(req, "referer")
  if (referer && host) {
    try {
      const r = new URL(referer)
      const h = new URL(`http://${host}`)
      if (r.hostname === h.hostname && (!h.port || r.port === h.port) && (r.pathname === PREFIX || r.pathname.startsWith(PREFIX + "/"))) return true
    } catch {}
  }
  if (!host) return false
  try {
    const o = new URL(origin)
    const h = new URL(`http://${host}`)
    if (o.hostname !== h.hostname) return false
    if (site === "cross-site") return false
    // When Host carries an explicit port, require an exact match. fnOS nginx forwards
    // a port-less Host ($host) and may also strip Sec-Fetch-Site, so the port is not
    // available for comparison; a matching Origin hostname is then the strongest check.
    return h.port ? o.port === h.port : true
  } catch {
    return false
  }
}

/**
 * Adapter-only write endpoints (settings sync / restart) must carry the custom
 * header set by the injected script. Cross-origin pages cannot send it without
 * a CORS preflight (which the gateway never grants).
 * The upstream HTML sets <meta name="referrer" content="no-referrer">, so a
 * real browser fetch carries no Referer at all; only when a Referer is present
 * do we also require it to belong to this app's PREFIX.
 */
function isAdapterRequest(req, expected) {
  if (headerValue(req, "x-fnos-adapter") !== expected) return false
  const referer = headerValue(req, "referer")
  if (!referer) return true
  try {
    const r = new URL(referer)
    return r.pathname === PREFIX || r.pathname.startsWith(PREFIX + "/")
  } catch {
    return false
  }
}

/**
 * WebSocket handshakes do not always carry Referer, and fnOS nginx forwards a port-less Host.
 * Accept a matching Origin hostname in that case (cross-site origins are still rejected);
 * non-browser clients without Origin remain allowed.
 */
function isSameOriginUpgrade(req) {
  const site = headerValue(req, "sec-fetch-site")
  if (site === "same-origin") return true
  if (site && site !== "same-origin") return false
  const origin = headerValue(req, "origin")
  if (!origin) return true
  const host = headerValue(req, "host")
  if (!host) return false
  try {
    const o = new URL(origin)
    const h = new URL(`http://${host}`)
    if (o.hostname !== h.hostname) return false
    if (h.port) return o.port === h.port
    const referer = headerValue(req, "referer")
    if (!referer) return true
    const r = new URL(referer)
    return r.hostname === h.hostname && (r.pathname === PREFIX || r.pathname.startsWith(PREFIX + "/"))
  } catch {
    return false
  }
}

function isAdminRequest(req) {
  if (DEV_BYPASS_ADMIN) return true
  const value = headerValue(req, "x-trim-isadmin")
  return value === "true"
}

function sendAdminOnly(req, res) {
  res.fnosDiagReason = "admin-only"
  const html = `<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>仅管理员可用</title>
<style>body{font:14px/1.6 system-ui;background:#fafafa;color:#1f1f1f;display:grid;place-items:center;min-height:100vh;margin:0}
.card{max-width:420px;padding:28px;border:1px solid #ddd;border-radius:16px;background:#fff}h1{font-size:18px;margin:0 0 8px}p{color:#666;margin:0}</style>
<div class="card"><h1>仅管理员可用</h1><p>Fncode for OpenCode 目前仅对 fnOS 管理员账号开放。请使用管理员账号登录后从桌面入口打开。</p></div></html>`
  sendText(res, 403, html, "text/html; charset=utf-8")
}

function sendJson(res, status, value, extraHeaders) {
  const body = Buffer.from(JSON.stringify(value))
  res.writeHead(status, { "content-type": "application/json; charset=utf-8", "content-length": String(body.length), "cache-control": "no-store", ...(extraHeaders || {}) })
  res.end(body)
}

function sendRecovery(req, res) {
  const state = supervisor.state
  const starting = state === "starting" || state === "restarting"
  const html = `<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<meta http-equiv="refresh" content="${starting ? 3 : 15}">
<title>OpenCode 服务未就绪</title>
<style>body{font:14px/1.6 system-ui;background:#fafafa;color:#1f1f1f;display:grid;place-items:center;min-height:100vh;margin:0}
.card{max-width:460px;padding:28px;border:1px solid #ddd;border-radius:16px;background:#fff}h1{font-size:18px;margin:0 0 8px}
p{color:#666;margin:0 0 10px}button{border:0;border-radius:18px;background:#111;color:#fff;padding:9px 18px;cursor:pointer}code{background:#f2f2f2;padding:1px 5px;border-radius:4px}</style>
<div class="card"><h1>${starting ? "OpenCode 正在启动…" : "OpenCode 服务未运行"}</h1>
<p>当前状态：<code>${state}</code>。${starting ? "页面将在几秒后自动刷新。" : "请点击下方按钮重启服务；若持续失败，请查看应用日志。"}</p>
<button id="restart">重启 OpenCode</button><p id="msg" style="margin-top:12px"></p></div>
<script>
document.getElementById('restart').onclick = async () => {
  const msg = document.getElementById('msg'); msg.textContent = '正在重启…';
  try { const r = await fetch('${PREFIX}/__gateway/restart', { method: 'POST', headers: { 'x-fnos-adapter': 'ui-restart' } });
    const v = await r.json(); msg.textContent = r.ok ? '已触发重启，请稍候刷新。' : (v.message || '重启失败');
  } catch (e) { msg.textContent = '重启失败：' + e.message }
}
</script></html>`
  sendText(res, 503, html, "text/html; charset=utf-8")
}



// ---------------------------------------------------------------------------
// UI settings sync bridge (adapter layer; upstream files untouched)
// ---------------------------------------------------------------------------
function isSyncSettingKey(key) {
  if (typeof key !== "string") return false
  // Legacy v2.5.1 settings key (bare) is still accepted so the upstream 2.6.x migration can
  // seed opencode.global.dat:settings.v3 on first load of a new access origin.
  if (/^settings\.v\d+$/.test(key)) return true
  if (key === "opencode-color-scheme") return true
  const prefix = "opencode.global.dat:"
  if (!key.startsWith(prefix)) return false
  const name = key.slice(prefix.length)
  if (!name) return false
  if (
    name === "server" ||
    name === "tips.queue" ||
    name === "plugin.updater.seen" ||
    name === "command.catalog.v1" ||
    name === "prompt-history.v1" ||
    name === "home.servers"
  ) return false
  if (name.startsWith("plugin.") || name.startsWith("command.catalog.") || name.startsWith("rune.launch.")) return false
  return true
}

function settingsUid(req) {
  const raw = headerValue(req, "x-trim-userid")
  const safe = String(raw || "").replace(/[^A-Za-z0-9_-]/g, "").slice(0, 48)
  return safe || null
}

function settingsSnapshotFile(uid) {
  return path.join(SETTINGS_DIR, `ui-${uid}.json`)
}

function readSettingsSnapshot(uid) {
  try {
    const raw = fs.readFileSync(settingsSnapshotFile(uid), "utf8")
    const parsed = JSON.parse(raw)
    if (!parsed || typeof parsed !== "object" || !parsed.values || typeof parsed.values !== "object") return null
    const values = {}
    for (const [key, value] of Object.entries(parsed.values)) {
      if (isSyncSettingKey(key) && typeof value === "string") values[key] = value
    }
    return { savedAt: Number(parsed.savedAt) || 0, values }
  } catch {
    return null
  }
}

function writeSettingsSnapshot(uid, values) {
  fs.mkdirSync(SETTINGS_DIR, { recursive: true, mode: 0o700 })
  const savedAt = Date.now()
  const file = settingsSnapshotFile(uid)
  const tmp = `${file}.${process.pid}.${savedAt}.${Math.random().toString(36).slice(2)}.tmp`
  fs.writeFileSync(tmp, JSON.stringify({ version: 1, savedAt, values }), { mode: 0o600 })
  try {
    fs.renameSync(tmp, file)
  } catch (err) {
    try { fs.unlinkSync(tmp) } catch {}
    throw err
  }
  return savedAt
}

// Serialize read-merge-write per user so two concurrent PUTs cannot lose keys.
const settingsWriteQueues = new Map()
function withSettingsLock(uid, fn) {
  const prev = settingsWriteQueues.get(uid) || Promise.resolve()
  const next = prev.then(fn, fn)
  settingsWriteQueues.set(uid, next)
  next.catch(() => {}).finally(() => {
    if (settingsWriteQueues.get(uid) === next) settingsWriteQueues.delete(uid)
  })
  return next
}

function readJsonBody(req, maxBytes) {
  return new Promise((resolve, reject) => {
    let size = 0
    let rejected = false
    const chunks = []
    req.on("data", (chunk) => {
      if (rejected) return
      size += chunk.length
      if (size > maxBytes) {
        rejected = true
        chunks.length = 0
        // Stop reading: the caller answers 413 with Connection: close and tears the socket down.
        req.pause()
        const err = new Error("payload too large")
        err.status = 413
        err.closeConnection = true
        reject(err)
        return
      }
      chunks.push(chunk)
    })
    req.on("end", () => {
      if (rejected) return
      try {
        resolve(JSON.parse(Buffer.concat(chunks).toString("utf8") || "{}"))
      } catch {
        const err = new Error("invalid json")
        err.status = 400
        reject(err)
      }
    })
    req.on("error", (err) => {
      if (!rejected) reject(err)
    })
  })
}

function safeJsonForScript(value) {
  return JSON.stringify(value).replace(/\u2028/g, "\\u2028").replace(/\u2029/g, "\\u2029")
}

/**
 * Build the bootstrap script served before the upstream app: restore the NAS snapshot into
 * localStorage, then keep saving local changes. Only `settings.v*` and non-sensitive
 * `opencode.global.dat:*` entries are synchronised.
 */
function buildSettingsBootstrapScript(uid) {
  const snapshot = uid ? readSettingsSnapshot(uid) : null
  const payload = snapshot ? { savedAt: snapshot.savedAt, values: snapshot.values } : null
  return `/* Fncode for OpenCode — fnOS UI settings sync (adapter layer; upstream files untouched) */
(function () {
  "use strict";
  var PREFIX = ${safeJsonForScript(PREFIX)};
  var UID = ${safeJsonForScript(uid || "")};
  var META_KEY = ${safeJsonForScript(SETTINGS_META_KEY)};
  var ENDPOINT = PREFIX + "/__gateway/ui-settings";
  var SNAPSHOT = ${payload ? safeJsonForScript(payload) : "null"};
  var saving = false, timer = null, pending = false;

  function isSyncKey(key) {
    if (typeof key !== "string") return false;
    if (/^settings\\.v\\d+$/.test(key)) return true;
    if (key === "opencode-color-scheme") return true;
    var prefix = "opencode.global.dat:";
    if (key.indexOf(prefix) !== 0) return false;
    var name = key.slice(prefix.length);
    if (!name) return false;
    if (name === "server" || name === "tips.queue" || name === "plugin.updater.seen" || name === "command.catalog.v1" || name === "prompt-history.v1" || name === "home.servers") return false;
    if (name.indexOf("plugin.") === 0 || name.indexOf("command.catalog.") === 0 || name.indexOf("rune.launch.") === 0) return false;
    return true;
  }

  function collect() {
    var out = {};
    var keys = [];
    try {
      for (var i = 0; i < localStorage.length; i++) {
        var k = localStorage.key(i);
        if (k && isSyncKey(k)) keys.push(k);
      }
      keys.sort();
      for (var j = 0; j < keys.length; j++) {
        var v = localStorage.getItem(keys[j]);
        if (typeof v === "string") out[keys[j]] = v;
      }
    } catch (e) {}
    return out;
  }

  function stable(values) {
    var keys = Object.keys(values).sort();
    var out = {};
    for (var i = 0; i < keys.length; i++) out[keys[i]] = values[keys[i]];
    return JSON.stringify(out);
  }

  function readMeta() {
    try {
      var m = JSON.parse(localStorage.getItem(META_KEY) || "{}");
      return {
        dirty: m.dirty === true,
        dirtyAt: Number(m.dirtyAt) || 0,
        lastServerSavedAt: Number(m.lastServerSavedAt) || 0
      };
    } catch (e) {
      return { dirty: false, dirtyAt: 0, lastServerSavedAt: 0 };
    }
  }

  function writeMeta(m) {
    try { localStorage.setItem(META_KEY, JSON.stringify(m)); } catch (e) {}
  }

  function markDirty() {
    var m = readMeta();
    m.dirty = true;
    if (!m.dirtyAt) m.dirtyAt = Date.now();
    writeMeta(m);
  }

  function schedule(ms) {
    if (timer) clearTimeout(timer);
    timer = setTimeout(function () { timer = null; save(false); }, ms == null ? 700 : ms);
  }

  function save(keepalive) {
    var values = collect();
    var s = stable(values);
    if (s === lastServerStable) { pending = false; return; }
    // Never wipe a non-empty NAS snapshot because browser storage was cleared/evicted.
    if (Object.keys(values).length === 0 && lastServerStable !== "{}") { pending = false; return; }
    if (saving && !keepalive) { schedule(500); return; }
    var body = JSON.stringify({ values: values });
    saving = true;
    fetch(ENDPOINT, {
      method: "PUT",
      headers: { "content-type": "application/json", "x-fnos-adapter": "ui-sync" },
      body: body,
      credentials: "same-origin",
      keepalive: !!keepalive
    })
      .then(function (r) { if (!r.ok) throw new Error("HTTP " + r.status); return r.json(); })
      .then(function (j) {
        if (j && j.ok) {
          lastServerStable = s;
          pending = false;
          var m = readMeta();
          m.dirty = false;
          m.dirtyAt = 0;
          m.lastServerSavedAt = Number(j.savedAt) || 0;
          writeMeta(m);
        }
      })
      .catch(function (err) {
        markDirty();
        try { console.warn("[fnos-ui-sync] settings save failed:", err && err.message ? err.message : err); } catch (e) {}
      })
      .then(function () { saving = false; if (pending) schedule(800); });
  }

  // 1) Restore the NAS snapshot before the upstream app boots, unless this browser has
  //    unsynced local changes (dirty) that must be uploaded first.
  var meta = readMeta();
  var applied = false;
  var localInitiallyEmpty = Object.keys(collect()).length === 0;
  var serverSavedAt = SNAPSHOT ? Number(SNAPSHOT.savedAt) || 0 : 0;
  // A newer server snapshot wins over a stale local dirty flag (e.g. earlier failed
  // uploads on multiple origins). A local change made after the snapshot stays local.
  var serverNewer = !!SNAPSHOT && serverSavedAt > (meta.dirtyAt || 0);
  if (SNAPSHOT && SNAPSHOT.values && (meta.dirty !== true || localInitiallyEmpty || serverNewer)) {
    try {
      var existing = collect();
      Object.keys(existing).forEach(function (key) {
        if (!Object.prototype.hasOwnProperty.call(SNAPSHOT.values, key)) localStorage.removeItem(key);
      });
      Object.keys(SNAPSHOT.values).forEach(function (key) {
        if (isSyncKey(key) && typeof SNAPSHOT.values[key] === "string") localStorage.setItem(key, SNAPSHOT.values[key]);
      });
      meta.dirty = false;
      meta.dirtyAt = 0;
      meta.lastServerSavedAt = serverSavedAt;
      writeMeta(meta);
      applied = true;
    } catch (e) {}
  }

  var lastServerStable = stable(SNAPSHOT && SNAPSHOT.values ? SNAPSHOT.values : {});
  var lastLocalStable = stable(collect());
  pending = lastLocalStable !== lastServerStable;
  if (pending) { markDirty(); schedule(900); }

  setInterval(function () {
    var values = collect();
    var s = stable(values);
    if (s !== lastLocalStable) {
      lastLocalStable = s;
      // Ignore empty local state when the NAS still has a snapshot (site data cleared/quota evicted).
      if (Object.keys(values).length === 0 && lastServerStable !== "{}") return;
      markDirty();
      pending = true;
      schedule(700);
    }
  }, 1000);

  function flushNow() {
    var values = collect();
    var s = stable(values);
    if (s === lastServerStable) return;
    if (Object.keys(values).length === 0 && lastServerStable !== "{}") return;
    markDirty();
    pending = true;
    save(true);
  }
  window.addEventListener("pagehide", flushNow);
  document.addEventListener("visibilitychange", function () {
    if (document.visibilityState === "hidden") flushNow();
  });

  window.__FNOS_UI_SYNC__ = {
    applied: applied,
    uid: UID,
    serverSavedAt: SNAPSHOT ? Number(SNAPSHOT.savedAt) || 0 : 0,
    isSyncKey: isSyncKey,
    collect: collect,
    flush: function () { return save(false); },
    meta: readMeta
  };
})();
`
}

function sendSettingsBackupPage(res) {
  const html = `<!doctype html><html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>设置导出/导入 · Fncode for OpenCode</title>
<style>body{font:14px/1.6 system-ui,-apple-system,"Segoe UI",sans-serif;background:#f7f8fa;color:#1f2328;margin:0;padding:24px}
.wrap{max-width:760px;margin:0 auto;background:#fff;border:1px solid #e5e7eb;border-radius:14px;padding:24px}
h1{font-size:20px;margin:0 0 12px}code{background:#f1f3f5;padding:1px 5px;border-radius:4px;word-break:break-all}
.row{display:flex;flex-wrap:wrap;gap:8px;margin:12px 0}button{border:0;border-radius:8px;background:#111;color:#fff;padding:8px 14px;cursor:pointer;font-size:13px}
button.sec{background:#eef0f2;color:#1f2328}textarea{width:100%;box-sizing:border-box;height:220px;font:12px/1.5 ui-monospace,SFMono-Regular,Menlo,monospace;border:1px solid #d0d7de;border-radius:8px;padding:10px;resize:vertical}
.hint{color:#57606a;font-size:12px}a{color:#2563eb}</style></head><body><div class="wrap">
<h1>设置导出 / 导入</h1>
<p>v1.0.19 起，OpenCode 的<b>界面设置</b>会自动同步到 NAS（按用户保存）；换网络/访问地址后打开应用会自动恢复，一般无需本页。本页保留用于手动备份、跨设备迁移或排查。</p>
<p>原理：界面设置保存在浏览器 <b>localStorage</b>（按协议 + 主机 + 端口隔离），网关在页面启动前注入适配脚本并从 NAS 快照恢复；<b>Provider/API Key、会话、项目</b>始终在 NAS 服务端，不参与此同步。</p>
<p>当前访问源：<code id="origin"></code></p>
<p>换地址后想保留界面设置：在旧地址打开本页 → 导出 → 复制 JSON；在新地址打开本页 → 粘贴 → 导入并刷新。更推荐始终使用同一个访问地址（例如固定使用 FN Connect 域名或固定内网地址）。</p>
<div class="row"><button id="export">导出当前设置</button><button class="sec" id="copy">复制</button><button class="sec" id="download">下载 JSON</button><button id="import">导入并刷新</button></div>
<p id="msg" class="hint" style="min-height:18px"></p>
<textarea id="data" placeholder="点击“导出当前设置”，或粘贴另一访问地址导出的 JSON…"></textarea>
<p class="hint">仅导出/导入本应用的 <code>opencode.*</code> 与 <code>settings.v3</code>；不含 Provider 密钥与会话（它们在服务端）。备份可能包含服务器连接信息，请勿公开。若同一地址使用久了设置仍丢失，可能是浏览器/WebView 清理站点数据或 localStorage 配额驱逐，可在本页随时导出备份。</p>
<p><a href="${PREFIX}/">返回应用</a></p>
</div><script>
var data=document.getElementById('data');
document.getElementById('origin').textContent=location.origin;
function collect(){var o={};for(var i=0;i<localStorage.length;i++){var k=localStorage.key(i);if(k&&(k.indexOf('opencode.')===0||k==='settings.v3'))o[k]=localStorage.getItem(k)}return o}
function payload(){return JSON.stringify({origin:location.origin,exportedAt:new Date().toISOString(),values:collect()},null,2)}
document.getElementById('export').onclick=function(){data.value=payload()};
function msg(t){document.getElementById('msg').textContent=t}
document.getElementById('copy').onclick=function(){if(!data.value)data.value=payload();if(navigator.clipboard&&navigator.clipboard.writeText){navigator.clipboard.writeText(data.value).then(function(){msg('已复制')},function(){data.select();msg('请手动复制选中内容')})}else{data.select();document.execCommand('copy');msg('已复制')}};
document.getElementById('download').onclick=function(){if(!data.value)data.value=payload();var b=new Blob([data.value],{type:'application/json'});var a=document.createElement('a');a.href=URL.createObjectURL(b);a.download='opencode-ui-settings-'+Date.now()+'.json';a.click();setTimeout(function(){URL.revokeObjectURL(a.href)},1000)};
document.getElementById('import').onclick=function(){try{var p=JSON.parse(data.value);var v=p.values||p;var n=0;Object.keys(v).forEach(function(k){if(typeof v[k]==='string'&&(k.indexOf('opencode.')===0||k==='settings.v3')){localStorage.setItem(k,v[k]);n++}});msg('已导入 '+n+' 项，即将刷新页面…');setTimeout(function(){location.reload()},600)}catch(e){msg('JSON 解析失败：'+e.message)}};
</script></body></html>`
  res.writeHead(200, { "content-type": "text/html; charset=utf-8", "content-length": String(Buffer.byteLength(html)), "cache-control": "no-store" })
  res.end(html)
}

function handleLocalRoute(req, res, rel) {
  if (rel === "/__gateway/ui-settings-bootstrap.js" && req.method === "GET") {
    const body = Buffer.from(buildSettingsBootstrapScript(settingsUid(req)))
    res.writeHead(200, {
      "content-type": "text/javascript; charset=utf-8",
      "content-length": String(body.length),
      "cache-control": "no-store",
      "x-content-type-options": "nosniff",
    })
    return res.end(body)
  }
  if (rel === "/__gateway/ui-settings" && (req.method === "PUT" || req.method === "POST")) {
    if (!isSameOriginRequest(req)) {
      log("WARN", "cross-origin ui-settings rejected", { origin: headerValue(req, "origin"), host: headerValue(req, "host"), site: headerValue(req, "sec-fetch-site"), adapter: headerValue(req, "x-fnos-adapter") })
      return sendJson(res, 403, { error: "forbidden", message: "跨站请求被拒绝。" })
    }
    if (!isAdapterRequest(req, "ui-sync")) {
      log("WARN", "ui-settings write without adapter header or from another app rejected", { referer: headerValue(req, "referer"), adapter: headerValue(req, "x-fnos-adapter") })
      return sendJson(res, 403, { error: "forbidden", message: "请求来源不是本应用页面。" })
    }
    const uid = settingsUid(req)
    if (!uid) return sendJson(res, 400, { error: "bad_request", message: "缺少用户标识（x-trim-userid）。" })
    return readJsonBody(req, MAX_SETTINGS_BYTES)
      .then((body) => {
        const values = body && body.values
        if (!values || typeof values !== "object" || Array.isArray(values)) {
          return sendJson(res, 400, { error: "bad_request", message: "values 必须是对象。" })
        }
        const cleaned = {}
        for (const [key, value] of Object.entries(values)) {
          if (!isSyncSettingKey(key) || typeof value !== "string") continue
          cleaned[key] = value
        }
        return withSettingsLock(uid, () => {
          // Merge with the existing snapshot: a missing key (e.g. localStorage quota eviction)
          // must never erase a previously saved preference.
          const existing = readSettingsSnapshot(uid)
          const merged = { ...(existing ? existing.values : {}), ...cleaned }
          const bytes = Buffer.byteLength(JSON.stringify(merged))
          if (bytes > MAX_SETTINGS_BYTES) return sendJson(res, 413, { error: "too_large", message: "设置快照超过大小限制。" })
          const savedAt = writeSettingsSnapshot(uid, merged)
          log("INFO", "ui settings saved", { uid, keys: Object.keys(merged).length, incoming: Object.keys(cleaned).length, bytes, savedAt })
          return sendJson(res, 200, { ok: true, savedAt, keys: Object.keys(merged).length })
        })
      })
      .catch((err) => {
        const status = Number(err && err.status) || 500
        const closeConnection = Boolean(err && err.closeConnection)
        if (!res.headersSent) sendJson(res, status, { error: status === 413 ? "too_large" : "bad_request", message: String((err && err.message) || err) }, closeConnection ? { connection: "close" } : undefined)
        else res.end()
        if (closeConnection) res.once("close", () => req.destroy())
      })
  }
  if (rel === "/__gateway/settings-backup" && req.method === "GET") return sendSettingsBackupPage(res)
  if (rel === "/__gateway/about" && req.method === "GET") {
    return sendJson(res, 200, {
      name: "Fncode for OpenCode",
      gatewayVersion: VERSION,
      upstreamVersion: UPSTREAM_VERSION,
      basePath: PREFIX,
      authorizedDirectoryCount: AUTHORIZED_PATHS.length,
      unofficial: true,
      notice: "Unofficial community build; OpenCode is a trademark of Anomaly.",
      license: "MIT (this package) + third-party NOTICE bundled in the FPK",
      uiSource: "upstream-bundled",
      settingsSync: true,
      upstream: { host: UPSTREAM_HOST, port: UPSTREAM_PORT, state: supervisor.state },
    })
  }
  if (rel === "/__gateway/diagnostics" && req.method === "GET") {
    return sendJson(res, 200, {
      name: "Fncode for OpenCode",
      version: VERSION,
      upstreamVersion: UPSTREAM_VERSION,
      upstreamPort: UPSTREAM_PORT,
      authorizedDirectories: authorizedDirectoryAccess(),
      projectPathGuide: PROJECT_PATHS_FILE,
      legacyLinksRemoved: LEGACY_LINKS_REMOVED,
      warnings: [
        ...(AUTHORIZED_PATHS.length === 0
          ? ["未配置授权目录。若你仍能在应用内访问旧目录，可能是 fnOS 卸载/撤销时未清理目录 ACL（已知平台行为）；请重新添加并删除授权，或联系飞牛支持。"]
          : []),
      ],
      dataDirs: {
        pkgetc: !!env.TRIM_PKGETC,
        pkgvar: !!env.TRIM_PKGVAR,
        pkgtmp: !!env.TRIM_PKGTMP,
      },
      upstream: {
        host: UPSTREAM_HOST,
        port: UPSTREAM_PORT,
        state: supervisor.state,
        pid: supervisor.pid ?? null,
        attempts: supervisor.attempts,
        lastError: supervisor.lastError || null,
      },
      settingsSync: (() => {
        const uid = settingsUid(req)
        const snapshot = readSettingsSnapshot(uid)
        return {
          enabled: true,
          uid,
          snapshot: snapshot
            ? { savedAt: snapshot.savedAt, keys: Object.keys(snapshot.values).length, bytes: Buffer.byteLength(JSON.stringify(snapshot.values)) }
            : null,
        }
      })(),
      notes: [
        "authorizedDirectories 来自 fnOS 生命周期环境变量 TRIM_DATA_ACCESSIBLE_PATHS。",
        "若列表为空：请在应用中心 → 本应用 → 应用设置 → 授权目录中添加目录并重启应用。",
        "readable=false 表示包用户 opencode-fnos 当前无该目录的读权限（授权未生效或路径在 /vol1 根下未授权）。",
      ],
    })
  }
  if (rel === "/__gateway/health" && req.method === "GET") {
    return sendJson(res, 200, { gateway: "ok", upstream: supervisor.state })
  }
  if (rel === "/__gateway/restart" && req.method === "POST") {
    if (!isSameOriginRequest(req)) {
      log("WARN", "cross-origin restart rejected", { origin: headerValue(req, "origin"), host: headerValue(req, "host"), site: headerValue(req, "sec-fetch-site"), adapter: headerValue(req, "x-fnos-adapter") })
      return sendJson(res, 403, { error: "forbidden", message: "跨站请求被拒绝。" })
    }
    if (!isAdapterRequest(req, "ui-restart")) {
      log("WARN", "restart without adapter header or from another app rejected", { referer: headerValue(req, "referer"), adapter: headerValue(req, "x-fnos-adapter") })
      return sendJson(res, 403, { error: "forbidden", message: "请求来源不是本应用页面。" })
    }
    log("INFO", "restart requested by admin")
    supervisor.restart().catch((err) => log("ERROR", "restart failed", { error: String(err.message || err) }))
    return sendJson(res, 202, { ok: true, state: "restarting" })
  }
  sendText(res, 404, "not found")
}

// ---------------------------------------------------------------------------
// upstream (opencode serve) supervision
// ---------------------------------------------------------------------------
function normalizeAuthorizedPaths() {
  const raw = String(env.GATEWAY_AUTHORIZED_PATHS || "")
  const result = []
  for (const entry of raw.split(":")) {
    const trimmed = entry.trim()
    if (!trimmed || !/^\/vol[0-9]+\//.test(trimmed)) continue
    const normalized = path.posix.normalize(trimmed)
    if (normalized.includes("..")) continue
    let resolved = normalized
    try {
      resolved = fs.realpathSync(normalized)
    } catch {
      // Directory may be temporarily inaccessible; keep the normalized path (fnOS ACL is authoritative).
    }
    if (!/^\/vol[0-9]+\//.test(resolved)) continue
    if (!result.includes(resolved)) result.push(resolved.replace(/\/+$/, ""))
  }
  return result
}

const AUTHORIZED_PATHS = normalizeAuthorizedPaths()
const WORKSPACE_DIR = path.join(PKGVAR, "workspace")
const PROJECT_PATHS_FILE = path.join(WORKSPACE_DIR, "PROJECT-PATHS.md")

/** Remove shortcut dirs created by earlier versions: opencode's fs.list hides symlinks, and the user asked for authorized-directory-only mode. */
function cleanupLegacyLinks() {
  const removed = []
  for (const dir of [path.join(WORKSPACE_DIR, ".authorized"), path.join(WORKSPACE_DIR, ".shared")]) {
    try {
      if (!fs.existsSync(dir)) continue
      const entries = fs.readdirSync(dir)
      const onlyGenerated = entries.every((entry) => {
        const full = path.join(dir, entry)
        try {
          return fs.lstatSync(full).isSymbolicLink() || entry === "README.md"
        } catch {
          return false
        }
      })
      if (!onlyGenerated) continue
      fs.rmSync(dir, { recursive: true, force: true })
      removed.push(path.basename(dir))
    } catch {}
  }
  return removed
}
const LEGACY_LINKS_REMOVED = cleanupLegacyLinks()

/** Real text file (visible in the web UI) listing folders that can be opened as projects. No symlinks. */
function writePathGuide() {
  const lines = [
    "# Project paths",
    "",
    "Copy one of these paths into \"Open project\" in the web UI.",
    "OpenCode treats the nearest Git repository root as the project root; run `git init` in a project folder to enable history/snapshots.",
    "",
    "## Authorized folders (App settings -> Accessible files)",
    ...(AUTHORIZED_PATHS.length
      ? AUTHORIZED_PATHS.map((target) => `- ${target}`)
      : ["- (none yet - add folders in App settings, then restart the app)"]),
    "",
    "## Private workspace",
    `- ${WORKSPACE_DIR}`,
    `- ${path.join(WORKSPACE_DIR, "default-project")} (default project)`,
    "",
    "Note: /vol1 root cannot be browsed; paste the exact folder path instead.",
    "",
  ]
  for (const target of [PROJECT_PATHS_FILE, path.join(WORKSPACE_DIR, "default-project", "PROJECT-PATHS.md")]) {
    try {
      fs.mkdirSync(path.dirname(target), { recursive: true })
      fs.writeFileSync(target, lines.join("\n"), "utf8")
    } catch {}
  }
}
writePathGuide()

function buildConfigContent() {
  if (env.GATEWAY_OPENCODE_CONFIG) return env.GATEWAY_OPENCODE_CONFIG
  // 模型/Provider/权限全部使用 opencode 原生能力（在应用内配置）。
  // 1) 禁用自更新，避免包内二进制被上游升级替换而破坏 FPK 管理。
  // 2) 启用上游 session_asset 实验开关（2.0.3）：2.6.1 的会话媒体面板/会话资产索引
  //    默认关闭，未开启时 /api/experimental/session/:id/asset 返回 503（“无法加载会话媒体”）。
  //    通过上游支持的 OPENCODE_CONFIG_CONTENT 配置启用，不修改上游文件。
  return JSON.stringify({ update: "disable", experimental: { session_asset: true } }, null, 2)
}

const CONFIG_CONTENT = buildConfigContent()

class UpstreamSupervisor {
  constructor() {
    this.child = null
    this.state = "stopped" // stopped | starting | running | restarting | failed
    this.attempts = 0
    this.stopping = false
    this.restartTimer = null
    this.readyTimer = null
    this.restartPromise = null
    this.pid = null
    this.lastError = ""
  }

  childEnv() {
    const result = {
      ...env,
      OPENCODE_PASSWORD: PASSWORD,
      OPENCODE_DISABLE_AUTOUPDATE: "1",
      OPENCODE_CONFIG_CONTENT: CONFIG_CONTENT,
    }
    for (const key of Object.keys(result)) {
      if (key.startsWith("TRIM_") || key.startsWith("wizard_") || key.startsWith("GATEWAY_") || key === "OPENCODE_PASSWORD_FILE") delete result[key]
    }
    if (!result.TMPDIR) result.TMPDIR = path.join(PKGVAR, "tmp")
    try {
      fs.mkdirSync(result.TMPDIR, { recursive: true })
    } catch {}
    return result
  }

  start() {
    if (this.child) return
    if (!OPENCODE_BIN || !fs.existsSync(OPENCODE_BIN)) {
      this.state = "failed"
      this.lastError = `opencode binary not found: ${OPENCODE_BIN}`
      log("ERROR", this.lastError)
      return
    }
    this.state = "starting"
    this.lastError = ""
    const args = ["serve", "--hostname", "127.0.0.1", "--port", String(UPSTREAM_PORT)]
    const workspaceRoot = path.join(PKGVAR, "workspace")
    try {
      fs.mkdirSync(workspaceRoot, { recursive: true })
    } catch {}
    // Prefer the dedicated default project (own Git repo) so sibling folders can be independent projects.
    let workspaceDir = workspaceRoot
    try {
      if (fs.statSync(path.join(workspaceRoot, "default-project")).isDirectory()) {
        workspaceDir = path.join(workspaceRoot, "default-project")
      }
    } catch {}
    log("INFO", "starting opencode", { bin: OPENCODE_BIN, args, cwd: workspaceDir })
    rotatePassword()
    const child = spawn(OPENCODE_BIN, args, {
      cwd: workspaceDir,
      env: this.childEnv(),
      stdio: ["ignore", "pipe", "pipe"],
    })
    this.child = child
    this.pid = child.pid
    try {
      fs.writeFileSync(path.join(PKGVAR, "upstream.pid"), String(child.pid), "utf8")
    } catch {}
    const pipe = (stream, level) => {
      let buffer = ""
      stream.setEncoding("utf8")
      stream.on("data", (chunk) => {
        buffer += chunk
        let idx
        while ((idx = buffer.indexOf("\n")) >= 0) {
          const line = buffer.slice(0, idx).trimEnd()
          buffer = buffer.slice(idx + 1)
          if (line) log(level, "upstream: " + line)
        }
      })
    }
    pipe(child.stdout, "INFO")
    pipe(child.stderr, "ERROR")
    child.on("error", (err) => {
      this.lastError = String(err.message || err)
      log("ERROR", "failed to spawn upstream", { error: this.lastError })
    })
    child.on("exit", (code, signal) => {
      // A newer child may already have replaced this one (e.g. after a restart).
      if (this.child !== child) return
      this.child = null
      try {
        const pidFile = path.join(PKGVAR, "upstream.pid")
        if (fs.readFileSync(pidFile, "utf8").trim() === String(child.pid)) fs.rmSync(pidFile, { force: true })
      } catch {}
      this.pid = null
      if (this.stopping) {
        this.state = "stopped"
        return
      }
      this.lastError = `upstream exited (code=${code}, signal=${signal})`
      log("ERROR", this.lastError)
      if (this.attempts >= MAX_RESTARTS) {
        this.state = "failed"
        return
      }
      this.attempts += 1
      const delay = Math.min(30000, 1000 * Math.pow(2, this.attempts - 1))
      this.state = "restarting"
      log("INFO", `restarting upstream in ${delay}ms (attempt ${this.attempts}/${MAX_RESTARTS})`)
      this.restartTimer = setTimeout(() => {
        this.restartTimer = null
        this.start()
      }, delay)
    })
    this.waitReady()
  }

  waitReady() {
    if (this.readyTimer) clearInterval(this.readyTimer)
    let checks = 0
    const attempt = () => {
      if (!this.child) {
        clearInterval(this.readyTimer)
        this.readyTimer = null
        return
      }
      checks += 1
      const req = http.get(
        {
          host: UPSTREAM_HOST,
          port: UPSTREAM_PORT,
          path: "/api/info",
          headers: { authorization: BASIC_AUTH, accept: "application/json" },
        },
        (res) => {
          res.resume()
          if (res.statusCode === 200) {
            this.state = "running"
            this.attempts = 0
            log("INFO", "upstream ready", { pid: this.pid })
            clearInterval(this.readyTimer)
            this.readyTimer = null
          }
        },
      )
      req.on("error", () => {})
      req.setTimeout(2000, () => req.destroy())
      if (checks >= 120) {
        // 120 * 500ms = 60s
        clearInterval(this.readyTimer)
        this.readyTimer = null
        if (this.state === "starting") {
          this.state = "failed"
          this.lastError = "upstream did not become ready within 60s"
          log("ERROR", this.lastError)
        }
      }
    }
    attempt()
    this.readyTimer = setInterval(attempt, 500)
  }

  async stop() {
    this.stopping = true
    if (this.restartTimer) {
      clearTimeout(this.restartTimer)
      this.restartTimer = null
    }
    if (this.readyTimer) {
      clearInterval(this.readyTimer)
      this.readyTimer = null
    }
    const child = this.child
    if (!child) {
      this.state = "stopped"
      return
    }
    await new Promise((resolve) => {
      let done = false
      const finish = () => {
        if (done) return
        done = true
        resolve()
      }
      child.once("exit", finish)
      try {
        child.kill("SIGTERM")
      } catch {
        finish()
      }
      setTimeout(() => {
        try {
          child.kill("SIGKILL")
        } catch {}
        finish()
      }, 10000)
    })
    if (this.child === child) this.child = null
    this.pid = null
    this.state = "stopped"
  }

  async restart() {
    if (this.restartPromise) return this.restartPromise
    this.restartPromise = (async () => {
      this.stopping = true
      await this.stop()
      this.stopping = false
      this.attempts = 0
      this.start()
    })().finally(() => {
      this.restartPromise = null
    })
    return this.restartPromise
  }
}

const supervisor = new UpstreamSupervisor()

// ---------------------------------------------------------------------------
// request router / servers
// ---------------------------------------------------------------------------
const LOG_REQUESTS = env.GATEWAY_LOG_REQUESTS === "1"

/**
 * Diagnostic build only: record method/path/host/origin/Sec-Fetch-Site and whether
 * identity/cookie headers were present. Values are never written, and only API,
 * gateway and state-changing requests are recorded.
 */
function noteRequestDiag(req, res) {
  if (!REQUEST_DIAG) return
  const reqPath = String(req.url || "").split("?")[0]
  const method = String(req.method || "").toUpperCase()
  if (!(reqPath.startsWith(PREFIX + "/api/") || reqPath.startsWith(PREFIX + "/__gateway/") || method !== "GET")) return
  const startedAt = Date.now()
  res.on("finish", () => {
    try {
      const entry = {
        ts: new Date().toISOString(),
        method,
        path: reqPath,
        host: headerValue(req, "host") || "",
        origin: headerValue(req, "origin") || "",
        site: headerValue(req, "sec-fetch-site") || "",
        cookie: req.headers.cookie ? "yes" : "no",
        trimAdmin: headerValue(req, "x-trim-isadmin") ? "yes" : "no",
        trimUser: headerValue(req, "x-trim-userid") ? "yes" : "no",
        status: res.statusCode,
        reason: res.fnosDiagReason || "",
        ms: Date.now() - startedAt,
      }
      fs.appendFileSync(REQUEST_DIAG, JSON.stringify(entry) + "\n", { mode: 0o644 })
      // The app may run with umask 077; the diagnostic file is deliberately readable
      // by the administrator (it contains no header values or secrets).
      fs.chmodSync(REQUEST_DIAG, 0o644)
      if (fs.statSync(REQUEST_DIAG).size > 2 * 1024 * 1024) fs.renameSync(REQUEST_DIAG, REQUEST_DIAG + ".1")
    } catch {}
  })
}

function handleRequest(req, res) {
  const startedAt = Date.now()
  noteRequestDiag(req, res)
  if (LOG_REQUESTS) {
    res.on("finish", () => {
      log("INFO", "request", { method: req.method, path: (req.url || "").split("?")[0], status: res.statusCode, ms: Date.now() - startedAt })
    })
  }
  try {
    const rawPath = String(req.url || "").split("?")[0]
    const rawSearch = String(req.url || "").includes("?") ? String(req.url).slice(String(req.url).indexOf("?")) : ""
    // The upstream Web UI uses relative asset URLs; a bare mount path would resolve them
    // against the parent directory. Redirect to the trailing-slash mount before proxying.
    if ((req.method === "GET" || req.method === "HEAD") && PREFIX && rawPath === PREFIX) {
      res.writeHead(308, { location: `${PREFIX}/${rawSearch}`, "cache-control": "no-store", "content-length": "0" })
      return res.end()
    }
    const parsed = resolvePath(req.url)
    if (!parsed) return sendText(res, 404, "not found")

    // Basic hardening: duplicated identity headers are never legitimate behind trim_http_cgi.
    for (const name of ["x-trim-userid", "x-trim-isadmin", "x-trim-username"]) {
      if (hasDuplicateHeader(req, name)) return sendText(res, 400, "bad request")
    }

    const { rel } = parsed
    // Health is safe to expose unauthenticated (only gateway/upstream state) and is used by monitors.
    if (rel === "/__gateway/health" && req.method === "GET") return handleLocalRoute(req, res, rel)
    if (!isAdminRequest(req)) return sendAdminOnly(req, res)
    if (rel.startsWith("/__gateway/")) return handleLocalRoute(req, res, rel)

    // State-changing proxied requests must be same-origin. Non-browser API clients have no
    // Origin and remain allowed; cross-site browser requests are rejected before reaching
    // the upstream (whose own Origin check is neutralized by the loopback rewrite).
    const method = String(req.method || "").toUpperCase()
    if (method !== "GET" && method !== "HEAD" && method !== "OPTIONS" && !isSameOriginRequest(req)) {
      log("WARN", "cross-origin proxy request rejected", { method, path: rel, origin: headerValue(req, "origin"), host: headerValue(req, "host"), site: headerValue(req, "sec-fetch-site") })
      res.fnosDiagReason = "cross-origin"
      return sendJson(res, 403, { error: "forbidden", message: "跨站请求被拒绝。" })
    }

    const search = req.url.includes("?") ? req.url.slice(req.url.indexOf("?")) : ""
    const api = isApiPath(rel)
    const htmlLike = req.method === "GET" && (isHtmlRequest(req) || rel === "/" || rel.endsWith(".html"))
    // When the upstream is not ready, HTML navigations get the recovery page; assets/API get 502.
    if (!api && req.method === "GET" && isHtmlRequest(req) && supervisor.state !== "running") {
      return sendRecovery(req, res)
    }
    // The upstream Web UI and API are both reverse-proxied. API/HTML requests ask for an
    // identity encoding (SSE/HTML injection); static assets keep the browser's encoding so
    // compressed Wasm/JS streams pass through unchanged.
    return proxyHttp(req, res, parsed.encodedRel + search, {
      identityEncoding: api || htmlLike,
      injectHtml: htmlLike,
    })
  } catch (err) {
    log("ERROR", "request handler crashed", { error: String(err.stack || err) })
    try {
      sendText(res, 500, "internal error")
    } catch {}
  }
}

const servers = []

function createGatewayServer() {
  const server = http.createServer(handleRequest)
  server.on("upgrade", handleUpgrade)
  server.on("clientError", (err, socket) => {
    log("ERROR", "client error", { error: String(err.message || err) })
    try {
      socket.end("HTTP/1.1 400 Bad Request\r\nConnection: close\r\n\r\n")
    } catch {}
  })
  servers.push(server)
  return server
}

function listenUnix() {
  if (!SOCKET_PATH) return
  try {
    fs.mkdirSync(path.dirname(SOCKET_PATH), { recursive: true })
  } catch {}
  try {
    fs.unlinkSync(SOCKET_PATH)
  } catch {}
  const server = createGatewayServer()
  process.umask(0o077)
  server.listen(SOCKET_PATH, () => {
    log("INFO", `listening on unix socket ${SOCKET_PATH}`)
  })
  server.on("error", (err) => {
    log("ERROR", "unix socket listen failed", { error: String(err.message || err) })
    process.exitCode = 1
    shutdown("listen-error")
  })
}

function listenTcp() {
  if (!DEBUG_TCP) return
  const server = createGatewayServer()
  server.listen(DEBUG_TCP, "127.0.0.1", () => {
    log("INFO", `listening on tcp 127.0.0.1:${DEBUG_TCP} (development only)`)
  })
}

let shuttingDown = false
async function shutdown(reason) {
  if (shuttingDown) return
  shuttingDown = true
  log("INFO", "shutting down", { reason })
  for (const server of servers) {
    try {
      server.closeAllConnections?.()
    } catch {}
    try {
      await new Promise((resolve) => server.close(resolve))
    } catch {}
  }
  await supervisor.stop()
  if (SOCKET_PATH) {
    try {
      fs.unlinkSync(SOCKET_PATH)
    } catch {}
  }
  log("INFO", "shutdown complete")
  process.exit(process.exitCode || 0)
}

process.on("SIGTERM", () => void shutdown("SIGTERM"))
process.on("SIGINT", () => void shutdown("SIGINT"))
process.on("uncaughtException", (err) => log("ERROR", "uncaughtException", { error: String(err.stack || err) }))
process.on("unhandledRejection", (err) => log("ERROR", "unhandledRejection", { error: String(err) }))

log("INFO", "gateway starting", {
  version: VERSION,
  prefix: PREFIX,
  upstream: `${UPSTREAM_HOST}:${UPSTREAM_PORT}`,
  socket: SOCKET_PATH,
  debugTcp: DEBUG_TCP || null,
  uiSource: "upstream-bundled",
  devBypassAdmin: DEV_BYPASS_ADMIN,
})
supervisor.start()
listenUnix()
listenTcp()
