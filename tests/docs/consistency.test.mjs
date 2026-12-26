import { test } from "node:test"
import assert from "node:assert/strict"
import fs from "node:fs"
import path from "node:path"
import crypto from "node:crypto"
import { fileURLToPath } from "node:url"

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..")
const APP = path.join(ROOT, "apps/opencode-fnos")
const read = (p) => fs.readFileSync(p, "utf8")
const sha256 = (p) => crypto.createHash("sha256").update(fs.readFileSync(p)).digest("hex")

function manifestField(name) {
  const m = read(path.join(APP, "manifest")).match(new RegExp(`^${name}\\s*=\\s*(.+)$`, "m"))
  return m ? m[1].trim() : ""
}

const VERSION = manifestField("version")
const BASE = JSON.parse(read(path.join(ROOT, "docs/upstream-baseline.json")))

test("version sources agree (manifest, baseline, gateway package, i18n, changelog)", () => {
  assert.match(VERSION, /^\d+\.\d+\.\d+(-[0-9A-Za-z][0-9A-Za-z.-]*)?$/, `bad manifest version: ${VERSION}`)
  assert.equal(VERSION.split("-")[0], BASE.upstream, "manifest base version must equal upstream baseline")
  assert.equal(read(path.join(APP, "app/server/BASELINE")).trim(), BASE.upstream, "BASELINE file")
  const gw = JSON.parse(read(path.join(ROOT, "packages/opencode-gateway/package.json")))
  assert.equal(gw.version, VERSION, "gateway package.json version")
  for (const loc of ["zh-CN", "en-US"]) {
    const m = read(path.join(APP, "i18n", loc)).match(/^changelog="(.*)"$/m)
    assert.ok(m, `${loc}: changelog line missing`)
    assert.ok(
      m[1].startsWith(`${VERSION}:`) || m[1].startsWith(`${VERSION}：`),
      `${loc}: changelog must start with ${VERSION}:`,
    )
  }
  const first = read(path.join(ROOT, "CHANGELOG.md")).match(/^## \[([^\]]+)\]/m)
  assert.equal(first?.[1], VERSION, "CHANGELOG first entry")
})

test("embedded baseline JSON in UPSTREAM-INTEGRITY.md matches docs/upstream-baseline.json", () => {
  const text = read(path.join(ROOT, "docs/UPSTREAM-INTEGRITY.md"))
  const section = text.split(/^## 2\./m)[1] || ""
  const m = section.match(/```json\n([\s\S]*?)```/)
  assert.ok(m, "embedded baseline JSON not found in UPSTREAM-INTEGRITY.md §2")
  assertSubset(BASE, JSON.parse(m[1]))
})

test("documented unsigned hashes match dist/SHA256SUMS.txt", {
  skip: fs.existsSync(path.join(ROOT, "dist/SHA256SUMS.txt")) ? false : "dist/SHA256SUMS.txt missing (clean checkout before build)",
}, () => {
  const sumsPath = path.join(ROOT, "dist/SHA256SUMS.txt")
  const sums = read(sumsPath).trim().split("\n").map((l) => {
    const [hash, name] = l.trim().split(/\s+/)
    return { hash, name }
  })
  const current = sums.filter((s) => s.name.includes(`v${VERSION}-`))
  assert.ok(current.length >= 1, `no v${VERSION} package in dist/SHA256SUMS.txt`)
  const docs = ["README.md", "docs/STATUS.md", "docs/VALIDATION.md", "docs/STORE-SUBMISSION.md", "dist/README.md"]
  for (const { hash, name } of current) {
    for (const doc of docs) {
      assert.ok(read(path.join(ROOT, doc)).includes(hash), `${doc} must reference ${name} (${hash.slice(0, 12)}…)`)
    }
  }
})

test("SHA256SUMS.txt covers the artifacts on disk", () => {
  // 默认只核对条目覆盖（快）；发布前设置 FNOS_DOC_CHECK_FULL=1 做完整 SHA256 复核。
  const full = process.env.FNOS_DOC_CHECK_FULL === "1"
  for (const dir of ["dist", "sign-build"]) {
    const sumsPath = path.join(ROOT, dir, "SHA256SUMS.txt")
    if (!fs.existsSync(sumsPath)) continue
    const listed = new Set()
    for (const line of read(sumsPath).trim().split("\n")) {
      const [want, name] = line.trim().split(/\s+/)
      const file = path.join(ROOT, dir, name)
      assert.ok(fs.existsSync(file), `${dir}/${name} is listed but missing`)
      listed.add(name)
      if (full) assert.equal(sha256(file), want, `${dir}/${name}`)
    }
    for (const name of fs.readdirSync(path.join(ROOT, dir)).filter((n) => n.endsWith(".fpk"))) {
      assert.ok(listed.has(name), `${dir}/${name} is missing from SHA256SUMS.txt`)
    }
  }
})

// --- Markdown links / anchors -------------------------------------------------

function assertSubset(actual, expected, where = "") {
  if (expected && typeof expected === "object" && !Array.isArray(expected)) {
    for (const [key, value] of Object.entries(expected)) {
      assert.ok(actual && Object.prototype.hasOwnProperty.call(actual, key), `${where}${key} missing`)
      assertSubset(actual[key], value, `${where}${key}.`)
    }
  } else {
    assert.deepEqual(actual, expected, `${where} differs`)
  }
}

function walk(dir, out = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (["node_modules", ".git", ".cache"].includes(entry.name)) continue
    const p = path.join(dir, entry.name)
    if (entry.isDirectory()) walk(p, out)
    else if (entry.name.endsWith(".md")) out.push(p)
  }
  return out
}

function slug(text) {
  return text
    .trim()
    .toLowerCase()
    .replace(/[^\p{L}\p{N}\s-]/gu, "")
    .replace(/\s+/g, "-")
}

function headingAnchors(file) {
  const seen = new Map()
  for (const line of read(file).split("\n")) {
    const m = line.match(/^#{1,6}\s+(.+?)\s*#*\s*$/)
    if (!m) continue
    const base = slug(m[1])
    const n = (seen.get(base) || 0) + 1
    seen.set(base, n)
    if (n > 1) seen.set(`${base}-${n - 1}`, 0)
  }
  return new Set([...seen.keys()])
}

test("all Markdown links resolve and anchors exist", () => {
  const files = walk(ROOT)
  assert.ok(files.length > 20, `expected many Markdown files, got ${files.length}`)
  const problems = []
  for (const file of files) {
    const text = read(file)
    for (const m of text.matchAll(/\]\(([^)\s]+)\)/g)) {
      let target = m[1].trim()
      if (target.startsWith("http://") || target.startsWith("https://") || target.startsWith("mailto:")) continue
      if (target.startsWith("<") && target.endsWith(">")) target = target.slice(1, -1)
      const hash = target.indexOf("#")
      const rawPath = hash >= 0 ? target.slice(0, hash) : target
      const anchor = hash >= 0 ? decodeURIComponent(target.slice(hash + 1)) : ""
      let resolved
      if (!rawPath) resolved = file
      else {
        const decoded = decodeURIComponent(rawPath)
        resolved = decoded.startsWith("/") ? decoded : path.resolve(path.dirname(file), decoded)
      }
      if (!fs.existsSync(resolved)) {
        problems.push(`${path.relative(ROOT, file)} -> ${target} (missing)`)
        continue
      }
      if (!anchor || fs.statSync(resolved).isDirectory()) continue
      if (/^L\d+(-L\d+)?$/.test(anchor)) {
        if (resolved.endsWith(".md")) {
          const end = Number((anchor.match(/L(\d+)$/) || [])[1])
          const lines = read(resolved).split("\n").length
          if (end > lines) problems.push(`${path.relative(ROOT, file)} -> ${target} (line ${end} > ${lines})`)
        }
        continue
      }
      if (resolved.endsWith(".md")) {
        if (!headingAnchors(resolved).has(anchor)) problems.push(`${path.relative(ROOT, file)} -> ${target} (anchor missing)`)
      }
    }
  }
  assert.deepEqual(problems, [], `broken Markdown links:\n  ${problems.join("\n  ")}`)
})
