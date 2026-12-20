import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";
import { homedir } from "node:os";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

/**
 * Put the shared model discipline for the active model into omp's system prompt.
 *
 * Selection and path rules live in `~/.agents/lib.js`; this adapter
 * only places the text. It becomes its own system block directly after block 0 —
 * the instruction template — so it stays ahead of the `<project-context>` footer,
 * inside the static cacheable prefix, and out of reach of compaction.
 */

type ModelRef = { provider?: string; providerID?: string; id: string };
type DisciplineLib = { disciplineFor(model: ModelRef, harness: string): string | undefined };

const AGENTS_HOME = process.env.AGENTS_HOME || join(homedir(), ".agents");
const LIB_PATH = join(AGENTS_HOME, "lib.js");
let lib: Promise<DisciplineLib> | undefined;

export default function modelDiscipline(pi: ExtensionAPI): void {
  pi.on("before_agent_start", async (event, ctx) => {
    const model = ctx.models.current();
    if (!model) return;

    const discipline = await (lib ??= import(pathToFileURL(LIB_PATH).href) as Promise<DisciplineLib>);
    const doc = discipline.disciplineFor(model, "omp");
    if (doc === undefined) return;

    const base = Array.isArray(event.systemPrompt)
      ? event.systemPrompt
      : [String(event.systemPrompt ?? "")];
    if (base.some((block) => block.includes(doc))) return;
    return { systemPrompt: base.length === 0 ? [doc] : [base[0], doc, ...base.slice(1)] };
  });
}
