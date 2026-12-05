#!/usr/bin/env node
/**
 * Static cross-reference scanner.
 *
 * Reads manifests and source text only. It never clones, downloads, installs,
 * or follows a reference. Resolution belongs to a separate, authorized phase.
 */

import { existsSync } from "node:fs"
import { readFile, readdir, writeFile } from "node:fs/promises"
import { homedir } from "node:os"
import { basename, dirname, join, relative, resolve } from "node:path"
import { fileURLToPath } from "node:url"

const DEFAULT_SKIP_DIRS = new Set([
  ".git",
  ".hg",
  ".svn",
  ".terraform",
  ".venv",
  "venv",
  "__pycache__",
  "node_modules",
  "vendor",
  "dist",
  "build",
  "target",
  "coverage",
  ".next",
  ".nuxt",
  ".cache",
  "Pods",
  "DerivedData",
])

const DEFAULT_EXCLUDES = [
  "**/.env",
  "**/.env.*",
  "**/*.age",
  "**/*.pem",
  "**/*.key",
  "**/id_rsa*",
  "**/id_ed25519*",
  "**/secrets/**",
]

const DEPENDENCY_SECTIONS = [
  "dependencies",
  "devDependencies",
  "peerDependencies",
  "optionalDependencies",
]

const ADAPTERS = [
  "gitmodules",
  "flake-lock",
  "package-json",
  "go-mod",
  "terraform",
  "dockerfile",
  "helm",
  "docs-urls",
]

function printHelp() {
  process.stdout.write(`Usage: scan-references.mjs [options]

Options:
  --root <dir>             Root to scan (default: .)
  --profile <file>         generated policy JSON (default: <root>/.omo/xref-trace/preset.json,
                           then ~/.config/xref-trace/preset.json,
                           then the skill's assets/policy.example.json)
  --out <file>             Write JSON here instead of stdout
  --include-docs           Scan Markdown links for repository and URL references
  --max-file-bytes <n>     Skip larger files (default: 1048576)
  --help                   Show this help

Adapters: ${ADAPTERS.join(", ")}
Output schema: xref-trace/references/v1
`)
}

function parseArgs(argv) {
  const options = {
    root: ".",
    profile: null,
    out: null,
    includeDocs: null,
    maxFileBytes: 1024 * 1024,
    help: false,
  }
  for (let index = 0; index < argv.length; index += 1) {
    const arg = argv[index]
    const value = () => {
      if (index + 1 >= argv.length) throw new Error(`${arg} requires a value`)
      index += 1
      return argv[index]
    }
    switch (arg) {
      case "--root":
        options.root = value()
        break
      case "--profile":
        options.profile = value()
        break
      case "--out":
        options.out = value()
        break
      case "--include-docs":
        options.includeDocs = true
        break
      case "--max-file-bytes": {
        const parsed = Number(value())
        if (!Number.isFinite(parsed) || parsed < 1) throw new Error("--max-file-bytes must be a positive number")
        options.maxFileBytes = parsed
        break
      }
      case "--help":
        options.help = true
        break
      default:
        throw new Error(`unknown argument: ${arg}`)
    }
  }
  return options
}

function skillRoot() {
  return resolve(dirname(fileURLToPath(import.meta.url)), "..")
}

function profileCandidates(root) {
  return [
    join(root, ".omo", "xref-trace", "preset.json"),
    join(root, ".omo", "xref-trace", "default.json"),
    join(homedir(), ".config", "xref-trace", "preset.json"),
    join(homedir(), ".config", "xref-trace", "default.json"),
    join(skillRoot(), "assets", "policy.example.json"),
  ]
}

async function resolveProfile(explicitPath, root) {
  if (explicitPath) {
    const path = resolve(explicitPath)
    if (!existsSync(path)) throw new Error(`policy not found: ${path}`)
    try {
      return { profile: JSON.parse(await readFile(path, "utf8")), profilePath: path }
    } catch (error) {
      throw new Error(`could not read policy ${path}: ${error.message}`)
    }
  }
  for (const path of profileCandidates(root)) {
    if (!existsSync(path)) continue
    try {
      return { profile: JSON.parse(await readFile(path, "utf8")), profilePath: path }
    } catch (error) {
      throw new Error(`could not read default policy ${path}: ${error.message}`)
    }
  }
  return { profile: null, profilePath: null }
}

function toPosix(path) {
  return path.split("\\").join("/")
}

function globToRegExp(glob) {
  const normalized = toPosix(glob)
  let source = "^"
  for (let index = 0; index < normalized.length; index += 1) {
    const char = normalized[index]
    if (char === "*" && normalized[index + 1] === "*") {
      source += ".*"
      index += 1
      if (normalized[index + 1] === "/") index += 1
      continue
    }
    if (char === "*") {
      source += "[^/]*"
      continue
    }
    if (char === "?") {
      source += "[^/]"
      continue
    }
    if ("\\^$+.|()[]{}".includes(char)) {
      source += `\\${char}`
      continue
    }
    source += char
  }
  source += "$"
  return new RegExp(source)
}

function matchesGlob(path, glob) {
  return globToRegExp(glob).test(toPosix(path))
}

function matchesAny(path, patterns) {
  return patterns.some((pattern) => matchesGlob(path, pattern))
}

function isExcluded(relativePath, patterns) {
  if (matchesAny(relativePath, patterns) || matchesAny(`${relativePath}/`, patterns)) return true
  return patterns.some((pattern) => {
    if (!pattern.endsWith("/**")) return false
    const prefix = pattern.slice(0, -3)
    return relativePath === prefix || relativePath.startsWith(`${prefix}/`)
  })
}

function makeLineLocator(text) {
  const starts = [0]
  for (let index = 0; index < text.length; index += 1) {
    if (text.charCodeAt(index) === 10) starts.push(index + 1)
  }
  return (offset) => {
    let low = 0
    let high = starts.length - 1
    while (low <= high) {
      const middle = (low + high) >> 1
      if (starts[middle] <= offset) low = middle + 1
      else high = middle - 1
    }
    return Math.max(1, high + 1)
  }
}

function normalizeGitUrl(raw) {
  let value = String(raw)
    .trim()
    .replace(/^git\+/, "")
    .replace(/^["']|["']$/g, "")
  const scp = /^git@([^:]+):(.+)$/.exec(value)
  if (scp) value = `https://${scp[1]}/${scp[2]}`
  value = value.replace(/\.git$/, "")
  const url = /^(?:https?|ssh):\/\/(?:[^@/]+@)?([^/]+)\/(.+)$/.exec(value)
  if (url) {
    let path = url[2].replace(/[?#].*$/, "").replace(/\/$/, "")
    path = path.split("/-/")[0]
    const markers = new Set([
      "issues",
      "pull",
      "pulls",
      "releases",
      "blob",
      "tree",
      "raw",
      "commit",
      "commits",
      "actions",
      "wiki",
      "discussions",
      "archive",
    ])
    const parts = path.split("/")
    const marker = parts.findIndex((part) => markers.has(part))
    if (marker >= 2) path = parts.slice(0, marker).join("/")
    return `${url[1]}/${path}`
  }
  return value.replace(/[?#].*$/, "").replace(/\/$/, "")
}

function normalizeProviderSource(source) {
  const value = String(source).trim()
  if (!value.includes("/")) return value
  const first = value.split("/")[0]
  if (first.includes(".")) return value
  return `registry.terraform.io/${value}`
}

function parseImage(image) {
  const value = String(image).trim()
  if (value.includes("@")) {
    const [identifier, digest] = value.split("@")
    return { identifier, constraint: `@${digest}` }
  }
  const lastSlash = value.lastIndexOf("/")
  const lastColon = value.lastIndexOf(":")
  if (lastColon > lastSlash) {
    return { identifier: value.slice(0, lastColon), constraint: value.slice(lastColon + 1) }
  }
  return { identifier: value, constraint: null }
}

function addReference(references, record) {
  const identifier = String(record.identifier ?? "").trim()
  if (!identifier) return
  references.push({
    kind: record.kind,
    identifier,
    constraint: record.constraint === null || record.constraint === undefined ? null : String(record.constraint).trim(),
    resolved: record.resolved ?? null,
    source: record.source,
    parent: record.parent ?? "root",
    metadata: record.metadata ?? {},
  })
}

function scanGitmodules(text, relativePath, add) {
  const lineAt = makeLineLocator(text)
  const section = /^\[submodule\s+"([^"]+)"\]\s*$/gm
  let match
  while ((match = section.exec(text))) {
    const next = text.indexOf("[submodule", section.lastIndex)
    const block = text.slice(match.index, next === -1 ? text.length : next)
    const url = /\burl\s*=\s*(.+)$/m.exec(block)
    if (!url) continue
    const path = /\bpath\s*=\s*(.+)$/m.exec(block)
    const branch = /\bbranch\s*=\s*(.+)$/m.exec(block)
    add({
      kind: "git-repo",
      identifier: normalizeGitUrl(url[1]),
      constraint: branch ? branch[1].trim() : null,
      source: { path: relativePath, line: lineAt(match.index) },
      metadata: { adapter: "gitmodules", name: match[1], path: path ? path[1].trim() : null },
    })
  }
}

function scanFlakeLock(text, relativePath, add, warn) {
  let document
  try {
    document = JSON.parse(text)
  } catch (error) {
    warn(`${relativePath}: could not parse flake.lock (${error.message})`)
    return
  }
  const lineAt = makeLineLocator(text)
  for (const [name, node] of Object.entries(document.nodes ?? {})) {
    if (name === "root" || node === null || typeof node !== "object") continue
    const locked = node.locked ?? {}
    const original = node.original ?? {}
    const type = locked.type ?? original.type
    const blockOffset = text.indexOf(`"${name}": {`)
    const offset = blockOffset === -1 ? text.indexOf(`"${name}"`) : blockOffset
    const source = { path: relativePath, line: lineAt(offset) }
    if (type === "github" || type === "gitlab" || type === "sourcehut") {
      const host = type === "github" ? "github.com" : type === "gitlab" ? "gitlab.com" : "sr.ht"
      const owner = locked.owner ?? original.owner
      const repo = locked.repo ?? original.repo
      if (!owner || !repo) continue
      add({
        kind: "git-repo",
        identifier: `${host}/${owner}/${repo}`,
        constraint: original.ref ?? locked.rev?.slice(0, 12) ?? null,
        source,
        metadata: { adapter: "flake-lock", node: name, locked, original },
      })
      continue
    }
    if (type === "git") {
      const url = locked.url ?? original.url
      if (!url) continue
      add({
        kind: "git-repo",
        identifier: normalizeGitUrl(url),
        constraint: original.ref ?? locked.rev?.slice(0, 12) ?? null,
        source,
        metadata: { adapter: "flake-lock", node: name, locked, original },
      })
      continue
    }
    if (type === "tarball") {
      const url = locked.url ?? original.url
      if (!url) continue
      add({
        kind: "archive",
        identifier: url,
        source,
        metadata: { adapter: "flake-lock", node: name, locked, original },
      })
      continue
    }
    if (type === "path") {
      const path = locked.path ?? original.path
      if (!path) continue
      add({
        kind: "path",
        identifier: path,
        source,
        metadata: { adapter: "flake-lock", node: name, locked, original },
      })
    }
  }
}

function scanPackageJson(text, relativePath, add, warn) {
  let document
  try {
    document = JSON.parse(text)
  } catch (error) {
    warn(`${relativePath}: could not parse package.json (${error.message})`)
    return
  }
  const lineAt = makeLineLocator(text)
  for (const section of DEPENDENCY_SECTIONS) {
    const dependencies = document[section]
    if (dependencies === null || typeof dependencies !== "object" || Array.isArray(dependencies)) continue
    const sectionOffset = text.indexOf(`"${section}"`)
    for (const [name, spec] of Object.entries(dependencies)) {
      const offset = text.indexOf(`"${name}"`, sectionOffset === -1 ? 0 : sectionOffset)
      add({
        kind: "npm-package",
        identifier: name,
        constraint: typeof spec === "string" ? spec : null,
        source: { path: relativePath, line: lineAt(offset) },
        metadata: { adapter: "package-json", section },
      })
    }
  }
}

function scanGoMod(text, relativePath, add) {
  const lineAt = makeLineLocator(text)
  const recordReplace = (spec, lineStart) => {
    const replace = /^(.+?)\s*=>\s*(.+)$/.exec(spec.trim())
    if (!replace) return
    const left = replace[1].trim().split(/\s+/)
    const right = replace[2].trim().split(/\s+/)
    const target = right[0]
    const isPath = target.startsWith(".") || target.startsWith("/") || target.startsWith("~")
    add({
      kind: isPath ? "path" : "go-module",
      identifier: target,
      constraint: right[1] ?? null,
      source: { path: relativePath, line: lineAt(lineStart) },
      metadata: {
        adapter: "go-mod",
        replace: true,
        from: left[0],
        fromVersion: left[1] ?? null,
        base: dirname(relativePath),
      },
    })
  }
  let offset = 0
  let inRequire = false
  let inReplace = false
  for (const line of text.split(/\r?\n/)) {
    const lineStart = offset
    offset += line.length + 1
    const trimmed = line.trim()
    if (trimmed === "" || trimmed.startsWith("//")) continue
    if (/^require\s*\($/.test(trimmed)) {
      inRequire = true
      continue
    }
    if (/^replace\s*\($/.test(trimmed)) {
      inReplace = true
      continue
    }
    if (inRequire && trimmed === ")") {
      inRequire = false
      continue
    }
    if (inReplace && trimmed === ")") {
      inReplace = false
      continue
    }
    if (inRequire) {
      const match = /^(\S+)\s+(\S+)(?:\s+\/\/\s*(.*))?$/.exec(trimmed)
      if (match) {
        add({
          kind: "go-module",
          identifier: match[1],
          constraint: match[2],
          source: { path: relativePath, line: lineAt(lineStart) },
          metadata: { adapter: "go-mod", indirect: /indirect/.test(match[3] ?? "") },
        })
      }
      continue
    }
    if (inReplace) {
      recordReplace(trimmed, lineStart)
      continue
    }
    const single = /^require\s+(\S+)\s+(\S+)/.exec(trimmed)
    if (single) {
      add({
        kind: "go-module",
        identifier: single[1],
        constraint: single[2],
        source: { path: relativePath, line: lineAt(lineStart) },
        metadata: { adapter: "go-mod", indirect: false },
      })
      continue
    }
    if (/^replace\s+/.test(trimmed)) {
      recordReplace(trimmed.replace(/^replace\s+/, ""), lineStart)
    }
  }
}

function findBlockEnd(text, openIndex) {
  let depth = 0
  let inString = false
  let escaped = false
  for (let index = openIndex; index < text.length; index += 1) {
    const char = text[index]
    if (inString) {
      if (escaped) escaped = false
      else if (char === "\\") escaped = true
      else if (char === '"') inString = false
      continue
    }
    if (char === '"') inString = true
    else if (char === "{") depth += 1
    else if (char === "}") {
      depth -= 1
      if (depth === 0) return index
    }
  }
  return -1
}

function scanTerraform(text, relativePath, add) {
  const lineAt = makeLineLocator(text)
  const providers = /\brequired_providers\s*\{/g
  let match
  while ((match = providers.exec(text))) {
    const open = text.indexOf("{", match.index)
    const close = findBlockEnd(text, open)
    if (close === -1) continue
    const block = text.slice(open + 1, close)
    const entry = /([A-Za-z0-9_-]+)\s*=\s*\{([\s\S]*?)\}/g
    let detail
    while ((detail = entry.exec(block))) {
      const body = detail[2]
      const source = /source\s*=\s*"([^"]+)"/.exec(body)?.[1] ?? null
      const version = /version\s*=\s*"([^"]+)"/.exec(body)?.[1] ?? null
      add({
        kind: "terraform-provider",
        identifier: normalizeProviderSource(source ?? detail[1]),
        constraint: version,
        source: { path: relativePath, line: lineAt(open + 1 + detail.index) },
        metadata: { adapter: "terraform", localName: detail[1], source },
      })
    }
    providers.lastIndex = close + 1
  }
  const modules = /\bmodule\s+"([^"]+)"\s*\{/g
  while ((match = modules.exec(text))) {
    const open = text.indexOf("{", match.index)
    const close = findBlockEnd(text, open)
    if (close === -1) continue
    const body = text.slice(open + 1, close)
    const source = /source\s*=\s*"([^"]+)"/.exec(body)?.[1]
    if (!source) {
      modules.lastIndex = close + 1
      continue
    }
    const version = /version\s*=\s*"([^"]+)"/.exec(body)?.[1] ?? null
    const sourceKind = source.startsWith(".")
      ? "local"
      : source.includes("://") || source.startsWith("git::")
        ? "git"
        : "registry"
    add({
      kind: "terraform-module",
      identifier: source,
      constraint: version,
      source: { path: relativePath, line: lineAt(match.index) },
      metadata: { adapter: "terraform", name: match[1], sourceKind, base: dirname(relativePath) },
    })
    modules.lastIndex = close + 1
  }
}

function scanDockerfile(text, relativePath, add) {
  const lineAt = makeLineLocator(text)
  const stages = new Set()
  let offset = 0
  for (const line of text.split(/\r?\n/)) {
    const lineStart = offset
    offset += line.length + 1
    const from = /^\s*FROM\s+(?:--platform=\S+\s+)?(\S+)(?:\s+AS\s+(\S+))?/i.exec(line)
    if (from) {
      const image = from[1].replace(/^["']|["']$/g, "")
      const stage = from[2]
      if (stage) stages.add(stage.toLowerCase())
      if (image.toLowerCase() === "scratch" || stages.has(image.toLowerCase())) continue
      const parsed = parseImage(image)
      add({
        kind: "container-image",
        identifier: parsed.identifier,
        constraint: parsed.constraint,
        source: { path: relativePath, line: lineAt(lineStart) },
        metadata: { adapter: "dockerfile", directive: "FROM", stage: stage ?? null, variable: image.includes("${") },
      })
      continue
    }
    const copy = /^\s*COPY\s+.*--from=(\S+)/i.exec(line)
    if (!copy) continue
    const image = copy[1].replace(/^["']|["']$/g, "")
    if (stages.has(image.toLowerCase()) || /^\d+$/.test(image)) continue
    const parsed = parseImage(image)
    add({
      kind: "container-image",
      identifier: parsed.identifier,
      constraint: parsed.constraint,
      source: { path: relativePath, line: lineAt(lineStart) },
      metadata: { adapter: "dockerfile", directive: "COPY --from", variable: image.includes("${") },
    })
  }
}

function scanHelmChart(text, relativePath, add) {
  const lineAt = makeLineLocator(text)
  let offset = 0
  let inDependencies = false
  let current = null
  const flush = () => {
    if (!current?.name) return
    const repository = current.repository ?? "local"
    add({
      kind: "helm-chart",
      identifier: `${repository}/${current.name}`,
      constraint: current.version ?? null,
      source: { path: relativePath, line: current.line },
      metadata: { adapter: "helm", name: current.name, repository: current.repository ?? null },
    })
    current = null
  }
  for (const line of text.split(/\r?\n/)) {
    const lineStart = offset
    offset += line.length + 1
    if (/^dependencies:\s*$/.test(line)) {
      inDependencies = true
      continue
    }
    if (inDependencies && /^\S/.test(line) && !line.startsWith("-") && !line.startsWith("#")) {
      flush()
      inDependencies = false
      continue
    }
    if (!inDependencies) continue
    const item = /^\s*-\s+name:\s*(.+?)\s*$/.exec(line)
    if (item) {
      flush()
      current = { name: item[1].replace(/^["']|["']$/g, ""), line: lineAt(lineStart) }
      continue
    }
    if (!current) continue
    const version = /^\s+version:\s*(.+?)\s*$/.exec(line)
    if (version) {
      current.version = version[1].replace(/^["']|["']$/g, "")
      continue
    }
    const repository = /^\s+repository:\s*(.+?)\s*$/.exec(line)
    if (repository) current.repository = repository[1].replace(/^["']|["']$/g, "")
  }
  flush()
}

function scanMarkdownUrls(text, relativePath, add) {
  const lineAt = makeLineLocator(text)
  const urls = /https?:\/\/[^\s<>()[\]"']+/g
  let match
  while ((match = urls.exec(text))) {
    const url = match[0].replace(/[.,;:]+$/, "")
    let host = ""
    try {
      host = new URL(url).hostname
    } catch {
      continue
    }
    if (host === "github.com" || host === "gitlab.com" || host === "bitbucket.org") {
      add({
        kind: "git-repo",
        identifier: normalizeGitUrl(url),
        source: { path: relativePath, line: lineAt(match.index) },
        metadata: { adapter: "docs-urls", url },
      })
    } else {
      add({
        kind: "url",
        identifier: url,
        source: { path: relativePath, line: lineAt(match.index) },
        metadata: { adapter: "docs-urls" },
      })
    }
  }
}

function isManifest(name, includeDocs) {
  return (
    name === ".gitmodules" ||
    name === "flake.lock" ||
    name === "package.json" ||
    name === "go.mod" ||
    name === "Chart.yaml" ||
    name === "Chart.yml" ||
    name === "Dockerfile" ||
    /\.Dockerfile$/i.test(name) ||
    /^Dockerfile\./i.test(name) ||
    /\.tf$/i.test(name) ||
    (includeDocs && /\.md$/i.test(name))
  )
}

async function walk(root, options, state) {
  const stack = [root]
  while (stack.length > 0) {
    const directory = stack.pop()
    let entries
    try {
      entries = await readdir(directory, { withFileTypes: true })
    } catch (error) {
      state.warnings.push(`${directory}: could not read directory (${error.message})`)
      continue
    }
    for (const entry of entries) {
      const absolute = join(directory, entry.name)
      const relativePath = toPosix(relative(root, absolute))
      if (entry.isDirectory()) {
        if (DEFAULT_SKIP_DIRS.has(entry.name)) continue
        if (isExcluded(relativePath, options.excludes)) continue
        stack.push(absolute)
        continue
      }
      if (!entry.isFile()) continue
      if (isExcluded(relativePath, options.excludes)) continue
      if (options.includes.length > 0 && !matchesAny(relativePath, options.includes)) continue
      if (!isManifest(entry.name, options.includeDocs)) continue
      state.files.push({ absolute, relativePath })
    }
  }
  state.files.sort((left, right) => left.relativePath.localeCompare(right.relativePath))
}

async function readText(file, maxFileBytes, warnings) {
  let buffer
  try {
    buffer = await readFile(file.absolute)
  } catch (error) {
    warnings.push(`${file.relativePath}: could not read file (${error.message})`)
    return null
  }
  if (buffer.length > maxFileBytes) {
    warnings.push(`${file.relativePath}: skipped (${buffer.length} bytes exceeds ${maxFileBytes})`)
    return null
  }
  if (buffer.includes(0)) {
    warnings.push(`${file.relativePath}: skipped (binary content)`)
    return null
  }
  return buffer.toString("utf8")
}

async function main() {
  const options = parseArgs(process.argv.slice(2))
  if (options.help) {
    printHelp()
    return
  }
  const root = resolve(options.root)
  const { profile, profilePath } = await resolveProfile(options.profile, root)
  const excludes = [...DEFAULT_EXCLUDES, ...(profile?.exclude ?? [])]
  const includes = profile?.include ?? []
  const includeDocs = options.includeDocs ?? profile?.includeDocs ?? false
  const adapterFilter = Array.isArray(profile?.adapters) ? new Set(profile.adapters) : null
  const enabled = (name) => adapterFilter === null || adapterFilter.has(name)
  const state = { files: [], warnings: [] }
  await walk(root, { excludes, includes, includeDocs }, state)
  const references = []
  const add = (record) => addReference(references, record)
  const warn = (message) => state.warnings.push(message)
  const usedAdapters = new Set()
  for (const file of state.files) {
    const name = basename(file.absolute)
    const text = await readText(file, options.maxFileBytes, state.warnings)
    if (text === null) continue
    if (name === ".gitmodules" && enabled("gitmodules")) {
      usedAdapters.add("gitmodules")
      scanGitmodules(text, file.relativePath, add)
    } else if (name === "flake.lock" && enabled("flake-lock")) {
      usedAdapters.add("flake-lock")
      scanFlakeLock(text, file.relativePath, add, warn)
    } else if (name === "package.json" && enabled("package-json")) {
      usedAdapters.add("package-json")
      scanPackageJson(text, file.relativePath, add, warn)
    } else if (name === "go.mod" && enabled("go-mod")) {
      usedAdapters.add("go-mod")
      scanGoMod(text, file.relativePath, add)
    } else if (/\.tf$/i.test(name) && enabled("terraform")) {
      usedAdapters.add("terraform")
      scanTerraform(text, file.relativePath, add)
    } else if ((name === "Dockerfile" || /\.Dockerfile$/i.test(name) || /^Dockerfile\./i.test(name)) && enabled("dockerfile")) {
      usedAdapters.add("dockerfile")
      scanDockerfile(text, file.relativePath, add)
    } else if ((name === "Chart.yaml" || name === "Chart.yml") && enabled("helm")) {
      usedAdapters.add("helm")
      scanHelmChart(text, file.relativePath, add)
    } else if (/\.md$/i.test(name) && includeDocs && enabled("docs-urls")) {
      usedAdapters.add("docs-urls")
      scanMarkdownUrls(text, file.relativePath, add)
    }
  }
  references.sort(
    (left, right) =>
      left.kind.localeCompare(right.kind) ||
      left.identifier.localeCompare(right.identifier) ||
      left.source.path.localeCompare(right.source.path) ||
      left.source.line - right.source.line,
  )
  const output = {
    schema: "xref-trace/references/v1",
    root,
    generatedAt: new Date().toISOString(),
    profile: profile?.name ?? null,
    profilePath,
    stats: {
      filesScanned: state.files.length,
      references: references.length,
      uniqueNodes: new Set(references.map((reference) => `${reference.kind}|${reference.identifier}`)).size,
      adapters: [...usedAdapters].sort(),
    },
    warnings: state.warnings,
    references,
  }
  const json = `${JSON.stringify(output, null, 2)}\n`
  if (options.out) await writeFile(options.out, json, "utf8")
  else process.stdout.write(json)
}

main().catch((error) => {
  process.stderr.write(`scan-references: ${error.message}\n`)
  process.exitCode = 1
})
