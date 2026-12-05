#!/usr/bin/env node
/**
 * Validate a references document and an xref-trace plan before starting a run.
 * This is a static check: no worker, network, clone, or install is started.
 */

import { readFile } from "node:fs/promises"

const KNOWN_KINDS = new Set([
  "git-repo",
  "go-module",
  "terraform-provider",
  "terraform-module",
  "npm-package",
  "helm-chart",
  "container-image",
  "archive",
  "url",
  "path",
])

const PROMPT_MARKERS = ["TASK:", "DELIVERABLE:", "SCOPE:", "VERIFY:", "STOP WHEN:"]

function printHelp() {
  process.stdout.write(`Usage: validate-plan.mjs --references <file> --plan <file>

Checks the reference schema and the mass-ulw definitions without running them.
Exit 0 when every check passes; exit 1 when any check fails.
`)
}

function parseArgs(argv) {
  const options = { references: null, plan: null, help: false }
  for (let index = 0; index < argv.length; index += 1) {
    const arg = argv[index]
    const value = () => {
      if (index + 1 >= argv.length) throw new Error(`${arg} requires a value`)
      index += 1
      return argv[index]
    }
    switch (arg) {
      case "--references":
        options.references = value()
        break
      case "--plan":
        options.plan = value()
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

class Checker {
  constructor() {
    this.failures = []
    this.warnings = []
  }

  pass(message) {
    process.stdout.write(`PASS ${message}\n`)
  }

  warn(message) {
    this.warnings.push(message)
    process.stdout.write(`WARN ${message}\n`)
  }

  fail(message) {
    this.failures.push(message)
    process.stdout.write(`FAIL ${message}\n`)
  }

  require(condition, message) {
    if (!condition) this.fail(message)
    return condition
  }

  finish() {
    process.stdout.write(`SUMMARY failures=${this.failures.length} warnings=${this.warnings.length}\n`)
    if (this.failures.length > 0) process.exitCode = 1
  }
}

function validateReferences(document, checker) {
  checker.require(document && typeof document === "object", "references document is an object")
  if (!document || typeof document !== "object") return
  checker.require(document.schema === "xref-trace/references/v1", "references schema is xref-trace/references/v1")
  checker.require(Array.isArray(document.references), "references is an array")
  if (!Array.isArray(document.references)) return
  const keys = new Set()
  for (const [index, reference] of document.references.entries()) {
    const label = `reference[${index}]`
    if (!reference || typeof reference !== "object") {
      checker.fail(`${label} is an object`)
      continue
    }
    checker.require(typeof reference.kind === "string" && reference.kind.length > 0, `${label}.kind is a non-empty string`)
    checker.require(typeof reference.identifier === "string" && reference.identifier.length > 0, `${label}.identifier is a non-empty string`)
    checker.require(reference.source && typeof reference.source === "object", `${label}.source is an object`)
    if (reference.source && typeof reference.source === "object") {
      checker.require(typeof reference.source.path === "string" && reference.source.path.length > 0, `${label}.source.path is a non-empty string`)
      checker.require(Number.isInteger(reference.source.line) && reference.source.line >= 1, `${label}.source.line is a positive integer`)
    }
    checker.require(typeof reference.parent === "string" && reference.parent.length > 0, `${label}.parent is a non-empty string`)
    if (typeof reference.kind === "string" && !KNOWN_KINDS.has(reference.kind)) {
      checker.warn(`${label}.kind is not a built-in kind: ${reference.kind}`)
    }
    const key = `${reference.kind}|${reference.identifier}|${reference.constraint ?? ""}`
    if (keys.has(key)) {
      checker.warn(`${label} duplicates edge key ${key}; deduplication happens in the planner`)
    }
    keys.add(key)
  }
  checker.pass(`references: ${document.references.length} records, ${keys.size} edge keys`)
}

function validateDefinition(definition, label, planKey, checker) {
  checker.require(definition && typeof definition === "object", `${label} is an object`)
  if (!definition || typeof definition !== "object") return
  checker.require(typeof definition.key === "string" && definition.key.length > 0, `${label}.key is a non-empty string`)
  checker.require(typeof definition.name === "string" && definition.name.length > 0, `${label}.name is a non-empty string`)
  checker.require(Array.isArray(definition.nodes) && definition.nodes.length > 0, `${label}.nodes is a non-empty array`)
  if (!Array.isArray(definition.nodes)) return
  checker.require(definition.nodes.length <= 64, `${label}.nodes is within the default 64-node cap`)
  const ids = new Set()
  const deliverables = new Map()
  for (const [index, node] of definition.nodes.entries()) {
    const nodeLabel = `${label}.nodes[${index}]`
    if (!node || typeof node !== "object") {
      checker.fail(`${nodeLabel} is an object`)
      continue
    }
    checker.require(typeof node.id === "string" && node.id.length > 0, `${nodeLabel}.id is a non-empty string`)
    checker.require(typeof node.category === "string" && node.category.length > 0, `${nodeLabel}.category is a non-empty string`)
    checker.require(typeof node.prompt === "string" && node.prompt.length > 0, `${nodeLabel}.prompt is a non-empty string`)
    if (typeof node.id === "string") {
      if (ids.has(node.id)) checker.fail(`${nodeLabel}.id is unique: ${node.id}`)
      ids.add(node.id)
    }
    if (typeof node.prompt === "string") {
      for (const marker of PROMPT_MARKERS) {
        checker.require(node.prompt.includes(marker), `${nodeLabel}.prompt contains ${marker}`)
      }
      checker.require(
        node.prompt.includes(planKey) || node.prompt.includes("{{key}}"),
        `${nodeLabel}.prompt carries the run key in its paths`,
      )
      if (/\/skill:showme|\bshowme\b/i.test(node.prompt)) {
        checker.warn(`${nodeLabel}.prompt mentions presentation; presentation belongs to the main session`)
      }
      const deliverable = /DELIVERABLE:\s*(\S+)/.exec(node.prompt)?.[1]
      if (deliverable) {
        if (deliverables.has(deliverable)) {
          checker.fail(`${nodeLabel}.DELIVERABLE is not shared with ${deliverables.get(deliverable)}: ${deliverable}`)
        }
        deliverables.set(deliverable, nodeLabel)
      }
    }
  }
  for (const [index, node] of definition.nodes.entries()) {
    if (!node || !Array.isArray(node.dependsOn)) continue
    for (const dependency of node.dependsOn) {
      checker.require(ids.has(dependency), `${label}.nodes[${index}].dependsOn exists: ${dependency}`)
    }
  }
  validateAcyclic(definition.nodes, label, checker)
}

function validateAcyclic(nodes, label, checker) {
  const byId = new Map(nodes.filter((node) => node && typeof node.id === "string").map((node) => [node.id, node]))
  const state = new Map()
  const visit = (id, path) => {
    if (state.get(id) === "done") return
    if (state.get(id) === "visiting") {
      checker.fail(`${label} has a dependency cycle: ${[...path, id].join(" -> ")}`)
      return
    }
    state.set(id, "visiting")
    const node = byId.get(id)
    for (const dependency of node?.dependsOn ?? []) {
      if (byId.has(dependency)) visit(dependency, [...path, id])
    }
    state.set(id, "done")
  }
  for (const id of byId.keys()) visit(id, [])
}

function validatePlan(document, referencesDocument, checker) {
  checker.require(document && typeof document === "object", "plan document is an object")
  if (!document || typeof document !== "object") return
  checker.require(document.schema === "xref-trace/plan/v1", "plan schema is xref-trace/plan/v1")
  checker.require(typeof document.key === "string" && document.key.length > 0, "plan.key is a non-empty string")
  checker.require(typeof document.workspace === "string" && document.workspace.length > 0, "plan.workspace is a non-empty string")
  checker.require(document.paths && typeof document.paths === "object", "plan.paths is an object")
  if (document.paths && typeof document.paths === "object") {
    for (const name of ["references", "reports", "report", "verification"]) {
      checker.require(typeof document.paths[name] === "string" && document.paths[name].includes(document.key), `plan.paths.${name} carries the run key`)
    }
  }
  checker.require(Array.isArray(document.waves), "plan.waves is an array")
  if (Array.isArray(document.waves)) {
    for (const [index, wave] of document.waves.entries()) validateDefinition(wave, `waves[${index}]`, document.key, checker)
  }
  validateDefinition(document.synthesis, "synthesis", document.key, checker)
  if (referencesDocument && Array.isArray(referencesDocument.references)) {
    const nodes = new Set(referencesDocument.references.map((reference) => `${reference.kind}|${reference.identifier}`))
    const stats = document.stats ?? {}
    if (typeof stats.nodes === "number" && stats.nodes !== nodes.size) {
      checker.warn(`plan.stats.nodes ${stats.nodes} differs from reference nodes ${nodes.size}`)
    }
  }
  checker.pass(`plan: ${document.waves?.length ?? 0} wave(s), ${document.synthesis?.nodes?.length ?? 0} synthesis node(s)`)
}

async function main() {
  const options = parseArgs(process.argv.slice(2))
  if (options.help) {
    printHelp()
    return
  }
  if (!options.references || !options.plan) throw new Error("--references and --plan are required")
  const checker = new Checker()
  const referencesDocument = JSON.parse(await readFile(options.references, "utf8"))
  const planDocument = JSON.parse(await readFile(options.plan, "utf8"))
  validateReferences(referencesDocument, checker)
  validatePlan(planDocument, referencesDocument, checker)
  checker.finish()
}

main().catch((error) => {
  process.stderr.write(`validate-plan: ${error.message}\n`)
  process.exitCode = 1
})
