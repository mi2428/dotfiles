import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";
import { readdirSync, readFileSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

/**
 * Append per-model-family guidance to the live system prompt.
 *
 * Drop Markdown files in `<agent-dir>/prompts/model-family/`. A file's basename
 * (without `.md`) is matched case-insensitively as a literal substring of the active
 * `provider/model-id`; the longest match wins, ties break alphabetically. Name a
 * file after the fragment it targets, such as `deepseek-v4.1-flash-1017.md` or a
 * broader `deepseek.md`. With no match the prompt is left untouched, so the bundled
 * template keeps ownership of everything it already renders.
 *
 * The file body is inserted as its own system block directly after block 0 — the
 * instruction template — which keeps it ahead of the `<project-context>` footer and
 * inside the static, cacheable prefix. It is not a user message and not a TTSR
 * reminder, so compaction cannot drop it.
 */

const DOC_EXTENSION = /\.md$/i;
const readCache = new Map<string, { mtimeMs: number; size: number; text: string }>();

/** Native agent directory, honoring profiles, PI_CONFIG_DIR and PI_CODING_AGENT_DIR. */
export function agentDir(env: NodeJS.ProcessEnv = process.env): string {
  const base = join(homedir(), env.PI_CONFIG_DIR ?? ".omp");
  const profile = env.OMP_PROFILE ?? env.PI_PROFILE;
  if (profile) return join(base, "profiles", profile, "agent");
  return env.PI_CODING_AGENT_DIR ?? join(base, "agent");
}

export function familyDocDir(env: NodeJS.ProcessEnv = process.env): string {
  return join(agentDir(env), "prompts", "model-family");
}

/**
 * Pick the most specific doc for `key`. `fileNames` are directory entries; only
 * `.md` files that are not dotfiles participate.
 */
export function pickFamilyDoc(
  key: string,
  fileNames: readonly string[],
): string | undefined {
  const needle = key.toLowerCase();
  let best: string | undefined;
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

/** Insert `doc` after block 0, skipping empty or already-present text. */
export function injectFamilyDoc(base: readonly string[], doc: string): string[] {
  const text = doc.trim();
  if (text === "" || base.some((block) => block.includes(text))) return [...base];
  return base.length === 0 ? [text] : [base[0], text, ...base.slice(1)];
}

function listDocs(dir: string): string[] {
  try {
    return readdirSync(dir);
  } catch {
    return [];
  }
}

function readDoc(dir: string, name: string): string | undefined {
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

export default function modelFamilyPrompt(pi: ExtensionAPI): void {
  pi.on("before_agent_start", (event, ctx) => {
    const model = ctx.models.current();
    if (!model) return;

    const dir = familyDocDir();
    const name = pickFamilyDoc(`${model.provider}/${model.id}`, listDocs(dir));
    if (name === undefined) return;

    const doc = readDoc(dir, name);
    if (doc === undefined) return;

    const base = Array.isArray(event.systemPrompt)
      ? event.systemPrompt
      : [String(event.systemPrompt ?? "")];
    const next = injectFamilyDoc(base, doc);
    const unchanged =
      next.length === base.length && next.every((block, index) => block === base[index]);
    if (unchanged) return;
    return { systemPrompt: next };
  });
}
