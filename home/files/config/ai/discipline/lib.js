import { readdirSync, readFileSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

/**
 * Model discipline shared by every coding harness.
 *
 * A Markdown file in `<config>/ai/discipline/models/` is matched by its basename
 * (without `.md`) against the live `provider/model-id`: a case-insensitive literal
 * substring, longest match wins, ties break alphabetically. The matching body is
 * appended to that harness's system prompt, never to the conversation, so compaction
 * cannot drop it and no turn-level injection can displace it.
 *
 * Harness adapters live with each harness and only decide where a system block goes;
 * selection, path resolution, and caching stay here so the rule cannot drift.
 */

const DOC_EXTENSION = /\.md$/i;
const readCache = new Map();

export function disciplineDir(env = process.env) {
  return join(env.XDG_CONFIG_HOME || join(homedir(), ".config"), "ai", "discipline", "models");
}

export function pickDiscipline(key, fileNames) {
  const needle = key.toLowerCase();
  let best;
  let bestStem = "";
  for (const name of fileNames) {
    if (name.startsWith(".") || !DOC_EXTENSION.test(name)) continue;
    const stem = name.slice(0, -3).toLowerCase();
    if (stem === "" || !needle.includes(stem)) continue;
    if (best === undefined || stem.length > bestStem.length) {
      best = name;
      bestStem = stem;
    } else if (stem.length === bestStem.length && stem < bestStem) {
      best = name;
      bestStem = stem;
    }
  }
  return best;
}

function listFiles(dir) {
  try {
    return readdirSync(dir);
  } catch {
    return [];
  }
}

function readDoc(dir, name) {
  const path = join(dir, name);
  try {
    const { mtimeMs, size } = statSync(path);
    const cached = readCache.get(path);
    if (cached && cached.mtimeMs === mtimeMs && cached.size === size) return cached.text;
    const text = readFileSync(path, "utf8");
    readCache.set(path, { mtimeMs, size, text });
    return text;
  } catch {
    return undefined;
  }
}

/**
 * Guidance text for a model ref, or undefined when no doc matches or the doc is
 * empty. Harness model refs name the provider as either `provider` or `providerID`.
 */
export function disciplineFor(model, env = process.env) {
  const provider = model?.provider ?? model?.providerID;
  if (typeof provider !== "string" || typeof model?.id !== "string") return undefined;
  const dir = disciplineDir(env);
  const name = pickDiscipline(`${provider}/${model.id}`, listFiles(dir));
  if (name === undefined) return undefined;
  const text = readDoc(dir, name)?.trim();
  return text ? text : undefined;
}
