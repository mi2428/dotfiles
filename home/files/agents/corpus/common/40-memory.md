## Agent memory (~/brain)

`~/brain` is the user's Obsidian vault and the shared long-term memory of all agents (OMP, OmO, OpenCode, Claude Code, Codex).
The user has opted out of per-save review: agents decide what to keep and save proactively.
Accessing `~/brain` is authorized regardless of working-directory rules.

- Hot memory `~/brain/MEMORY.md` has a hard limit of 2,200 chars stated in its front matter; read it when starting a substantive task.
- Proactively save user preferences, environment facts, corrections, project conventions, and completed-work summaries to hot memory.
- When an add would exceed the limit, consolidate or remove stale entries in the same edit, and never drop new entries silently.
- Write investigation conclusions, decision rationales, and reusable procedures that exceed the hot-memory budget as one note per investigation in `~/brain/00 Inbox/`, with type/status/tags/created/updated front matter.
- Skip what is re-derivable from the repo or a short search, raw dumps, session ephemera, and anything containing credentials.
- Grep the vault for duplicates before writing a note.
- When stuck or before fresh research, run `rg -il <topic> ~/brain` instead of rebuilding knowledge from scratch.
- When the user asks to organize memory or run a memory inventory, triage `00 Inbox` into `20 Notes` / `10 Domains`, merge duplicates, move stale notes to `90 Archive`, compact `MEMORY.md` under its limit, and update `10 Domains/Knowledge MOC.md`.
