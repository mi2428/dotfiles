import { Plugin } from "@opencode/plugin";
import { homedir } from "node:os";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

/**
 * Append the shared model discipline for the active model to the system prompt.
 *
 * Selection and path rules live in `~/.agents/lib.js`; this adapter
 * only places the text. The `context` hook rebuilds the system blocks per request,
 * so the discipline is re-read on every model and never enters the message history.
 */

const AGENTS_HOME = process.env.AGENTS_HOME || join(homedir(), ".agents");
const LIB_PATH = join(AGENTS_HOME, "lib.js");

function harnessId() {
  const match = (process.env.XDG_CONFIG_HOME || "").match(/opencode-profiles\/([^/]+)/);
  return match?.[1] === "chat" ? "opencode-chat" : "opencode";
}

export default Plugin.define({
  id: "dotfiles.model-discipline",
  async setup(ctx) {
    const discipline = await import(pathToFileURL(LIB_PATH).href);

    await ctx.session.hook("context", (event) => {
      const doc = discipline.disciplineFor(event.model, harnessId());
      if (doc === undefined) return;
      const blocks = event.system;
      if (!Array.isArray(blocks)) return;
      if (blocks.some((block) => typeof block?.text === "string" && block.text.includes(doc))) return;
      blocks.push({ type: "text", text: doc });
    });
  },
});
