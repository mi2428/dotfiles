import { homedir } from "node:os";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

/**
 * Append the shared model discipline for the active model to OmO's system prompt.
 *
 * Selection and path rules live in `~/.agents/lib.js`; this adapter
 * only places the text. Senpi exposes the system prompt as one string, so the text
 * is appended to it — still system content, still re-sent every request.
 */

const AGENTS_HOME = process.env.AGENTS_HOME || join(homedir(), ".agents");
const LIB_PATH = join(AGENTS_HOME, "lib.js");
let lib;

export default function modelDiscipline(pi) {
  pi.on("before_agent_start", async (event, ctx) => {
    const model = ctx.model;
    if (!model) return;

    const discipline = await (lib ??= import(pathToFileURL(LIB_PATH).href));
    const doc = discipline.disciplineFor(model, "omo");
    if (doc === undefined) return;

    const base = typeof event.systemPrompt === "string" ? event.systemPrompt : String(event.systemPrompt ?? "");
    if (base.includes(doc)) return;
    return { systemPrompt: `${base}\n\n${doc}` };
  }, { previewSafe: true });
}
