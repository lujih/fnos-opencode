/**
 * Fncode for OpenCode — fnOS unified-gateway adapter (skeleton, M0)
 *
 * Responsibilities (see report/opencode-fnos-开发计划.md §4.4):
 *  1. Serve the prebuilt Web UI (built with `--base=/app/opencode-fnos/`) from OPENCODE_UI_DIR
 *     - /_assets/*, /icons/*: immutable cache
 *     - index.html: no-cache + CSP
 *     - SPA fallback for unknown GET under the prefix
 *     - sw.js: no-op service worker
 *  2. Reverse proxy /api, /auth, /openapi.json to http://127.0.0.1:PORT
 *     - inject Authorization: Basic base64("opencode:" + password)
 *     - stream request/response bodies (attachments, SSE); pass Range through
 *     - WS upgrade handling with the same auth injection
 *  3. Local control routes: /__gateway/about, /__gateway/restart (admin only)
 *  4. Admin check from X-Trim-Isadmin, reject client-supplied X-Trim-* duplicates
 *  5. Supervise `opencode serve`: spawn, log, exponential backoff (max 5), recovery page
 *  6. Listen on GATEWAY_SOCKET (Unix socket) with umask 077
 *
 * TODO(D1–D11): implement the modules below; this file is the wiring skeleton only.
 */
import { createServer } from "node:http"
import { readFileSync } from "node:fs"

const env = process.env
const socketPath = env.GATEWAY_SOCKET ?? ""
const prefix = (env.GATEWAY_PREFIX ?? "/app/opencode-fnos").replace(/\/+$/, "")
const upstream = env.OPENCODE_UPSTREAM ?? "127.0.0.1:4096"
const passwordFile = env.OPENCODE_PASSWORD_FILE ?? ""
const uiDir = env.OPENCODE_UI_DIR ?? ""
const opencodeBin = env.OPENCODE_BIN ?? ""

if (!socketPath || !passwordFile || !uiDir) {
  console.error("[gateway] missing GATEWAY_SOCKET / OPENCODE_PASSWORD_FILE / OPENCODE_UI_DIR")
  process.exit(1)
}

const password = readFileSync(passwordFile, "utf8").trim()
const auth = "Basic " + Buffer.from(`opencode:${password}`).toString("base64")

// TODO: import { createStaticHandler, createProxyHandler, createUpstreamSupervisor, createRecoveryPage } ...
const server = createServer((req, res) => {
  // TODO: static / proxy / local routes
  res.writeHead(501, { "content-type": "text/plain; charset=utf-8" })
  res.end("gateway skeleton: not implemented yet\n")
})

process.umask(0o077)
server.listen(socketPath, () => {
  console.log(`[gateway] listening on ${socketPath} prefix=${prefix} upstream=${upstream} bin=${opencodeBin}`)
})
