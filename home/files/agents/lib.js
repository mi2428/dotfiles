import { readFileSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

/**
 * Runtime prompt resolver shared by every harness.
 *
 * `~/.agents/routes.json` maps an exact `provider/model-id` to a canonical model
 * key. That key selects `prompts/model/<key>.json` and, when present,
 * `prompts/harness-model/<harness>/<key>.json`. The runtime target manifest
 * controls the order. Static scopes (common, platform, harness) are composed at
 * build time and never enter this resolver.
 */

const textCache = new Map();
const jsonCache = new Map();

export function agentsHome(env = process.env) {
  return env.AGENTS_HOME || join(homedir(), ".agents");
}

export function routesPath(env = process.env) {
  return join(agentsHome(env), "routes.json");
}

function readText(env, path) {
  const full = join(agentsHome(env), path);
  try {
    const { mtimeMs, size } = statSync(full);
    const cached = textCache.get(full);
    if (cached && cached.mtimeMs === mtimeMs && cached.size === size) return cached.text;
    const text = readFileSync(full, "utf8");
    textCache.set(full, { mtimeMs, size, text });
    return text;
  } catch {
    return undefined;
  }
}

function readJson(env, path) {
  const full = join(agentsHome(env), path);
  try {
    const { mtimeMs, size } = statSync(full);
    const cached = jsonCache.get(full);
    if (cached && cached.mtimeMs === mtimeMs && cached.size === size) return cached.value;
    const value = JSON.parse(readFileSync(full, "utf8"));
    jsonCache.set(full, { mtimeMs, size, value });
    return value;
  } catch {
    return undefined;
  }
}

function readRoutes(env) {
  const routes = readJson(env, "routes.json");
  return routes && typeof routes === "object" && !Array.isArray(routes) ? routes : {};
}

function scopeBlocks(env, harness, modelKey, scope) {
  if (scope === "model") {
    const manifest = readJson(env, `prompts/model/${modelKey}.json`);
    return Array.isArray(manifest?.blocks) ? manifest.blocks : [];
  }
  if (scope === "harness-model") {
    const manifest = readJson(env, `prompts/harness-model/${harness}/${modelKey}.json`);
    return Array.isArray(manifest?.blocks) ? manifest.blocks : [];
  }
  return [];
}

function composeRuntime(env, harness, modelKey) {
  const target = readJson(env, "prompts/targets/runtime.json");
  const includes = Array.isArray(target?.include) ? target.include : ["model", "harness-model"];
  const blocks = includes.flatMap((scope) => scopeBlocks(env, harness, modelKey, scope));
  const texts = blocks
    .map((path) => readText(env, path)?.trim())
    .filter((text) => text !== undefined && text !== "");
  return texts.length === 0 ? undefined : texts.join("\n\n");
}

/**
 * Unmanaged machine-local overlay. These paths are intentionally absent from
 * Home Manager and `prompts.lock.json`, so a local note can change without a
 * rebuild and without entering the repository.
 */
function localPrompt(env, harness, modelKey) {
  const paths = [
    "local/common.md",
    `local/harness/${harness}.md`,
    ...(modelKey ? [`local/models/${modelKey}.md`] : []),
    "local.md",
  ];
  const texts = paths
    .map((path) => readText(env, path)?.trim())
    .filter((text) => text !== undefined && text !== "");
  return texts.length === 0 ? undefined : texts.join("\n\n");
}

function withLocal(env, harness, modelKey) {
  const runtime = modelKey ? composeRuntime(env, harness, modelKey) : undefined;
  const local = localPrompt(env, harness, modelKey);
  if (runtime && local) return `${runtime}\n\n${local}`;
  return runtime ?? local;
}

/**
 * Runtime prompt for a model ref. `model.provider` or `model.providerID` names
 * the provider. Returns the routed model prompt plus the machine-local overlay.
 * Unknown models still receive the overlay; otherwise returns undefined.
 */
export function disciplineFor(model, harness, env = process.env) {
  const provider = model?.provider ?? model?.providerID;
  if (typeof provider !== "string" || typeof model?.id !== "string") return undefined;
  const key = `${provider}/${model.id}`;
  const routes = readRoutes(env);
  if (Object.hasOwn(routes, key)) {
    const route = routes[key];
    if (typeof route?.model === "string") return withLocal(env, harness, route.model);
    return localPrompt(env, harness);
  }
  const wildcard = `${provider}/*`;
  if (Object.hasOwn(routes, wildcard)) {
    const route = routes[wildcard];
    if (typeof route?.model === "string") return withLocal(env, harness, route.model);
    return localPrompt(env, harness);
  }
  return localPrompt(env, harness);
}
