import { Plugin } from "@opencode/plugin";
import { homedir } from "node:os";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

/**
 * Append the shared model discipline for the active model to the system prompt.
 *
 * Selection and path rules live in `~/.config/ai/discipline/lib.js`; this adapter
 * only places the text. The `context` hook rebuilds the system blocks per request,
 * so the discipline is re-read on every model and never enters the message history.
 */

const LIB_PATH = join(homedir(), ".config", "ai", "discipline", "lib.js");

export default Plugin.define({
  id: "dotfiles.model-discipline",
  async setup(ctx) {
    const discipline = await import(pathToFileURL(LIB_PATH).href);

    await ctx.session.hook("context", (event) => {
      const doc = discipline.disciplineFor(event.model);
      if (doc === undefined) return;
      const blocks = event.system;
      if (!Array.isArray(blocks)) return;
      if (blocks.some((block) => typeof block?.text === "string" && block.text.includes(doc))) return;
      blocks.push({ type: "text", text: doc });
    });
  },
});
