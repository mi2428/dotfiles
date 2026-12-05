#!/usr/bin/env node
/**
 * Generate the run policy that xref-trace and plan-dag consume.
 *
 * This is a deterministic helper, not the decision-maker. The agent supplies
 * the request-derived fields (name, title, lenses, sections, limits); the
 * helper detects which adapters the root actually needs and writes one JSON
 * policy under the run workspace.
 */

import { existsSync } from "node:fs"
import { readFile, readdir, writeFile } from "node:fs/promises"
import { dirname, join, resolve } from "node:path"
import { fileURLToPath } from "node:url"

const SKIP_DIRS = new Set([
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

function printHelp() {
  process.stdout.write(`Usage: make-policy.mjs [options]

Options:
  --root <dir>             Root to inspect (default: .)
  --preset <file>          Optional preset to start from
  --out <file>             Write policy JSON here instead of stdout
  --name <name>            Policy name (default: generated)
  --title <title>          Report title
  --lenses <a,b,c>         Architecture lenses
  --sections <a,b,c>       Report sections
  --max-depth <n>          Override maxDepth
  --max-references <n>     Override maxReferences
  --max-nodes <n>          Override maxNodesPerWave
  --include-docs           Scan Markdown links
  --exclude <glob>         Add an exclusion (repeatable)
  --expand <a,b,c>         Override expand kinds
  --terminal <a,b,c>       Override terminal kinds
  --help                   Show this help

The generated policy is a normal JSON file accepted by
scan-references.mjs and plan-dag.mjs via --profile.
`)
}

function parseArgs(argv) {
  const options = {
    root: ".",
    preset: null,
    out: null,
    name: "generated",
    title: null,
    lenses: null,
    sections: null,
    maxDepth: null,
    maxReferences: null,
    maxNodes: null,
    includeDocs: null,
    excludes: [],
    expand: null,
    terminal: null,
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
      case "--preset":
        options.preset = value()
        break
      case "--out":
        options.out = value()
        break
      case "--name":
        options.name = value()
        break
      case "--title":
        options.title = value()
        break
      case "--lenses":
        options.lenses = value()
        break
      case "--sections":
        options.sections = value()
        break
      case "--max-depth":
        options.maxDepth = value()
        break
      case "--max-references":
        options.maxReferences = value()
        break
      case "--max-nodes":
        options.maxNodes = value()
        break
      case "--include-docs":
        options.includeDocs = true
        break
      case "--exclude":
        options.excludes.push(value())
        break
      case "--expand":
        options.expand = value()
        break
      case "--terminal":
        options.terminal = value()
        break
      case "--help":
        options.help = true
        break
      default:
        throw new Error(`unknown argument: ${arg}`)
    }
  }
  return options
}

function csv(value) {
  return value
    .split(",")
    .map((item) => item.trim())
    .filter(Boolean)
}

function positiveInteger(value, name) {
  const parsed = Number(value)
  if (!Number.isInteger(parsed) || parsed < 1) throw new Error(`${name} must be a positive integer`)
  return parsed
}

function skillRoot() {
  return resolve(dirname(fileURLToPath(import.meta.url)), "..")
}

async function readJson(path, label) {
  try {
    return JSON.parse(await readFile(path, "utf8"))
  } catch (error) {
    throw new Error(`could not read ${label} ${path}: ${error.message}`)
  }
}

async function detectAdapters(root) {
  const adapters = new Set()
  let hasDocs = false
  const stack = [root]
  while (stack.length > 0) {
    const directory = stack.pop()
    let entries
    try {
      entries = await readdir(directory, { withFileTypes: true })
    } catch {
      continue
    }
    for (const entry of entries) {
      const absolute = join(directory, entry.name)
      if (entry.isDirectory()) {
        if (!SKIP_DIRS.has(entry.name)) stack.push(absolute)
        continue
      }
      if (!entry.isFile()) continue
      const name = entry.name
      if (name === ".gitmodules") adapters.add("gitmodules")
      else if (name === "flake.lock") adapters.add("flake-lock")
      else if (name === "package.json") adapters.add("package-json")
      else if (name === "go.mod") adapters.add("go-mod")
      else if (/\.tf$/i.test(name)) adapters.add("terraform")
      else if (name === "Dockerfile" || /\.Dockerfile$/i.test(name) || /^Dockerfile\./i.test(name)) {
        adapters.add("dockerfile")
      } else if (name === "Chart.yaml" || name === "Chart.yml") adapters.add("helm")
      else if (/\.md$/i.test(name)) hasDocs = true
    }
  }
  return { adapters: [...adapters].sort(), hasDocs }
}

async function resolvePreset(explicitPath) {
  if (!explicitPath) return { preset: null, presetPath: null }
  const path = resolve(explicitPath)
  if (!existsSync(path)) throw new Error(`preset not found: ${path}`)
  return { preset: await readJson(path, "preset"), presetPath: path }
}

async function main() {
  const options = parseArgs(process.argv.slice(2))
  if (options.help) {
    printHelp()
    return
  }
  const root = resolve(options.root)
  const base = await readJson(join(skillRoot(), "assets", "policy.example.json"), "base policy")
  const { preset, presetPath } = await resolvePreset(options.preset)
  const policy = { ...base, ...(preset ?? {}) }
  const detected = await detectAdapters(root)
  const adapters = [
    ...(detected.adapters.length > 0 ? detected.adapters : policy.adapters ?? base.adapters),
  ]
  if (options.includeDocs ?? policy.includeDocs ?? false) {
    if (detected.hasDocs && !adapters.includes("docs-urls")) adapters.push("docs-urls")
  }
  const lenses = options.lenses ? csv(options.lenses) : policy.lenses ?? base.lenses
  const sections = options.sections ? csv(options.sections) : policy.output?.sections ?? base.output.sections
  const exclude = [
    ...new Set([...(base.exclude ?? []), ...(policy.exclude ?? []), ...options.excludes]),
  ].sort()
  const output = {
    ...base.output,
    ...(policy.output ?? {}),
    ...(options.title ? { title: options.title } : {}),
    sections,
  }
  const result = {
    ...policy,
    name: options.name,
    adapters: [...new Set(adapters)].sort(),
    expand: options.expand ? csv(options.expand) : policy.expand ?? base.expand,
    terminal: options.terminal ? csv(options.terminal) : policy.terminal ?? base.terminal,
    maxDepth:
      options.maxDepth === null
        ? policy.maxDepth ?? base.maxDepth
        : positiveInteger(options.maxDepth, "--max-depth"),
    maxReferences:
      options.maxReferences === null
        ? policy.maxReferences ?? base.maxReferences
        : positiveInteger(options.maxReferences, "--max-references"),
    maxNodesPerWave:
      options.maxNodes === null
        ? policy.maxNodesPerWave ?? base.maxNodesPerWave
        : positiveInteger(options.maxNodes, "--max-nodes"),
    includeDocs: options.includeDocs ?? policy.includeDocs ?? base.includeDocs,
    lenses,
    output,
    exclude,
    metadata: {
      generatedAt: new Date().toISOString(),
      root,
      preset: presetPath,
    },
  }
  const json = `${JSON.stringify(result, null, 2)}\n`
  if (options.out) await writeFile(options.out, json, "utf8")
  else process.stdout.write(json)
}

main().catch((error) => {
  process.stderr.write(`make-policy: ${error.message}\n`)
  process.exitCode = 1
})
